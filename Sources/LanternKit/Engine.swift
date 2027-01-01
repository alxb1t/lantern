import Foundation

/// Reads the Mac on its schedule, keeps the history in its folder, and answers what a screen asks.
///
/// `run` does the work, for as long as its task lives. All else can be asked at any time.
public actor Engine {
    let time: any EngineTime
    let record: Record
    private let load: Asker<Load>
    private let processes: Asker<[RunningProcess]>
    private let power: Asker<Power>
    private let serviceList: Asker<ServiceList>
    private let healthAskers: HealthAskers
    /// The free space, which is asked with each reading of the load: the health asks by itself, for its record.
    private let freeSpace: Asker<Disk>
    /// What the user can set. The screens share it.
    public nonisolated let settings: SettingsStore
    let folders: any FolderScanner
    /// The CPU time that the scans used, and what says it of a thread.
    let scanCost = ScanCost()
    let scanClock: @Sendable () -> Duration
    private let ownCost: Asker<Cost>
    let home: String
    let serviceDetail: any ServiceDetailReader
    let definitions: any ServiceDefinitionReader
    let runsAsker: Asker<ServiceDetail>
    let definitionAsker: Asker<ServiceDetail>
    let definitionFileAsker: Asker<ServiceDefinition>

    private var schedule: Schedule
    private var meter = CPUMeter()
    private var thrift = Thrift()
    /// How many screens are open. More than one can be.
    private(set) var openScreens = 0
    /// Whether a screen was open since the last look at the cost.
    private var hadScreen = false
    private var stretch: Stretch
    private(set) var lastTick: Moment
    /// The last sleep, as long as no row came after it.
    private var lastSleep: DateInterval?
    private var pause: Task<Void, any Error>?
    private var listeners: [UUID: AsyncStream<Change>.Continuation] = [:]

    private(set) var lastLoad: (date: Date, load: Load)?
    /// Since when the load has its level. Nothing after a time that nobody saw.
    private(set) var levelRun: LevelRun?
    /// Until when that is good enough to show, by `Moment.awake`. Nothing when it is not any more.
    private(set) var dataEnds: Duration?
    /// What used the CPU between the last two readings of the processes.
    private(set) var heaviest: [ProcessUse] = []
    /// What is told to the user.
    var notices: NoticeState

    /// What the engine knows of the disk, but for its free space.
    var scanState = ScanState()

    /// The errands that take their time, beside the round of the others: nothing waits for them.
    private var beside: [Errand: Task<Void, Never>] = [:]
    private var knownServices: KnownServices
    private var areServicesRead = false
    /// Whether an answer has come by now, be it that the Mac does not give them.
    private(set) var areServicesAsked = false
    private(set) var isHealthAsked = false
    private var dailyHealth: DailyHealth
    /// What was told of the free space last.
    private var toldDisk = Answer<ShownDisk>.notReadYet
    /// Whether the last row of the minute could not be written.
    private(set) var isMinuteLost = false
    /// The newest changes that could not be written yet.
    private var unwritten: [ServiceID: ServiceChange] = [:]
    private var unwrittenTallies: [ServiceID: ServiceTally] = [:]

    /// Opens the record in this folder, and makes the folder when it is not there. It throws a `RecordError` when
    /// the record is not one that it can go on with.
    public init(mac: Mac, folder: URL, time: any EngineTime = SystemTime()) throws {
        try self.init(mac: mac, folder: folder, time: time, patience: nil)
    }

    /// For the tests: with another limit for any reading, one for the size of the record, and another place for the days
    /// of the health.
    init(
        mac: Mac, folder: URL, time: any EngineTime, patience: Duration?, mostPages: Int? = nil,
        timeZone: TimeZone = .autoupdatingCurrent,
        scanClock: @escaping @Sendable () -> Duration = { ScanThread.cpuTime }
    ) throws {
        self.time = time
        record = try Record(folder: folder, mostPages: mostPages)
        load = Asker(mac.load, patience: patience ?? Limits.patience)
        processes = Asker(mac.processes, patience: patience ?? Limits.patience)
        power = Asker(mac.power, patience: patience ?? Limits.patience)
        serviceList = Asker(
            ServiceListReader(mac), patience: patience ?? Limits.patienceWithServices)
        healthAskers = HealthAskers(mac, patience: patience ?? Limits.patienceWithHealth)
        freeSpace = Asker(mac.disk, patience: patience ?? Limits.patience)
        ownCost = Asker(mac.cost, patience: patience ?? Limits.patience)
        home = mac.home
        settings = SettingsStore(folder: folder)
        folders = mac.folders
        self.scanClock = scanClock
        serviceDetail = mac.serviceDetail
        definitions = mac.definitions
        runsAsker = Asker(patience: patience ?? Limits.patience)
        definitionAsker = Asker(patience: patience ?? Limits.patience)
        definitionFileAsker = Asker(patience: patience ?? Limits.patience)
        knownServices = KnownServices(
            changes: try record.newestChanges(), tallies: try record.tallies(),
            lastSeen: try record.lastMinute()?.end)
        let start = time.now
        dailyHealth = try DailyHealth(record: record, timeZone: timeZone, now: start.date)
        schedule = Schedule(start: start.elapsed)
        stretch = Stretch(start: start)
        lastTick = start
        levelRun = try record.levelRun(at: start)
        let lastScan = try record.lastScan()
        let listed = settings.now.codeFolders
        scanState.last = listed.map { lastScan?.within($0) } ?? lastScan
        notices = NoticeState(sent: try record.notices(), at: start)
    }

    // MARK: The work

    /// Reads and records until its task is cancelled.
    public func run() async {
        lookForCodeFolders()
        await goRound()
        // A run whose task is not cancelled has only run out of pretend time.
        await windUp(isEnding: Task.isCancelled)
    }

    /// Cuts off what is at work beside the round, and waits for it.
    private func windUp(isEnding: Bool) async {
        // Noted before the scan is cut off: that ends it, and whoever waits for its end asks at once for more.
        if isEnding { scanState.isEnding = true }
        for task in beside.values { task.cancel() }
        notices.cancel()
        scanState.task?.cancel()
        scanState.again?.cancel()
        await settle()
    }

    /// Ends an engine that is not let go yet, and closes its record: a test removes the folder after that. It is called
    /// when `run` is over, or was never called. From then on the record answers nothing.
    func close() async {
        await windUp(isEnding: true)
        record.database.close()
    }

    /// Waits until nothing is at work beside the round.
    func settle() async {
        for task in beside.values { await task.value }
        // After the errands, for the health is told of by the one that has read it.
        await notices.overload?.value
        await notices.health?.value
        await scanState.task?.value
        await scanState.again?.value
    }

    private func goRound() async {
        await weigh(at: time.now)
        while !Task.isCancelled {
            await tick()
            let next = nextTick
            let tolerance = schedule.interval(of: .power) * Limits.lateness
            let pause = Task { [time] in try await time.wait(until: next, tolerance: tolerance) }
            self.pause = pause
            let end = await withTaskCancellationHandler {
                await pause.result
            } onCancel: {
                pause.cancel()
            }
            // A cancelled pause is one that `setScreenOpen` has cut short. Any other error ends the time.
            if case .failure(let error) = end, !(error is CancellationError) { return }
        }
    }

    /// Each screen, the popover and the window, says once that it opens and once that it is closed. While any is open the
    /// Mac is read more often, and at once.
    public func setScreenOpen(_ isOpen: Bool) {
        openScreens = max(0, openScreens + (isOpen ? 1 : -1))
        guard schedule.isScreenOpen != (openScreens > 0) else { return }
        change { $0.isScreenOpen = openScreens > 0 }
        if isOpen { hadScreen = true }
        pause?.cancel()
    }

    /// When there is something to do again: an errand, or to say that there is no data any more.
    private var nextTick: Duration {
        guard let dataEnds else { return schedule.next }
        let now = time.now
        return min(schedule.next, now.elapsed + (dataEnds - now.awake))
    }

    private func tick() async {
        let moment = time.now
        noticeGap(until: moment)
        lastTick = moment
        let due = schedule.take(at: moment.elapsed)
        if due.contains(.services) {
            goBeside(.services) { await $0.readServices(at: moment) }
        }
        if due.contains(.health) {
            goBeside(.health) { await $0.readHealth(at: moment) }
        }
        await read(due, at: moment)
        if due.contains(.record), !Task.isCancelled {
            closeMinute(at: moment)
            // On battery it waits. A scan that runs when the plug goes out is finished.
            if schedule.isOnMains { scanIfDue(at: moment) }
            await weigh(at: moment)
        }
        if let end = dataEnds, end <= time.now.awake {
            dataEnds = nil
            levelRun = nil
            tell(.noData)
        }
        noticeOverload()
    }

    /// Looks at what the engine costs, and has the schedule give way when that is too much, or no more.
    private func weigh(at moment: Moment) async {
        guard let cost = await ownCost.ask() else { return }
        // Only what to give way can change is weighed. No scan is cheaper for it, and one a day is by plan (A5); nor is
        // what is drawn, on the main thread (plan 12, D6).
        thrift.take(
            cost.cpuTime - scanCost.total - cost.mainThread, at: moment.awake, hadScreen: hadScreen)
        hadScreen = schedule.isScreenOpen
        guard schedule.givesWay != thrift.givesWay else { return }
        change { $0.givesWay = thrift.givesWay }
        tell(.givesWay(thrift.givesWay))
    }

    private func read(_ due: Set<Errand>, at moment: Moment) async {
        // All at the same time, so that one that hangs keeps no other waiting.
        await withDiscardingTaskGroup { group in
            if due.contains(.power) {
                group.addTask { await self.readPower() }
            }
            if due.contains(.load) {
                group.addTask { await self.readLoad(at: moment) }
                group.addTask { await self.readFreeSpace(at: moment) }
            }
            if due.contains(.processes) {
                group.addTask { await self.readProcesses(at: moment) }
            }
        }
    }

    /// Runs an errand beside the round. While the last one of its kind still goes on, there is no new one.
    private func goBeside(
        _ errand: Errand, _ work: @escaping @Sendable (isolated Engine) async -> Void
    ) {
        guard beside[errand] == nil else { return }
        beside[errand] = Task {
            await work(self)
            beside[errand] = nil
        }
    }

    /// Sees whether nobody was there since the last tick, for the Mac slept or the engine was held up. Then nobody can
    /// say which minute what is new belongs to: what was read before is a row that ends with its last reading, and
    /// all begins anew. The minute in which the Mac fell asleep may have no reading, and then it has no row.
    private func noticeGap(until moment: Moment) {
        let passed = moment.elapsed - lastTick.elapsed
        let slept = moment.asleep(since: lastTick)
        let isAsleep = slept > Limits.noSleep
        guard isAsleep || passed > schedule.interval(of: .record) * Limits.missedReadings
        else { return }
        keep(stretch, until: stretch.lastReading)
        stretch = Stretch(start: moment)
        levelRun = nil
        meter = CPUMeter()
        heaviest = []
        knownServices.noticeGap()
        schedule.beginAfterAGap(at: moment.elapsed)
        if isAsleep { keepSleep(of: slept, until: moment) }
    }

    /// Keeps a sleep that is over. When it ended is not known, only that it did since the last tick: a reading that
    /// was due in the sleep comes as soon as the Mac wakes, so the sleep is taken to end now.
    private func keepSleep(of slept: Duration, until moment: Moment) {
        var asleep = DateInterval(
            start: moment.date - slept / .seconds(1), duration: slept / .seconds(1))
        if let last = lastSleep,
            case let awake = asleep.start.timeIntervalSince(last.end),
            awake >= 0, awake < Limits.shortWake / .seconds(1)
        {
            asleep = DateInterval(start: last.start, end: asleep.end)
        }
        lastSleep = asleep
        tryToWrite {
            try record.add(asleep: asleep)
            tell(.asleep(asleep))
        }
    }

    private func readPower() async {
        guard let power = await power.ask(), power.isOnMains != schedule.isOnMains else { return }
        change { $0.isOnMains = power.isOnMains }
        tell(.power)
    }

    /// Changes the schedule, and with it the time after which there is no data. When the load is now to be read more
    /// often, three readings may be missed from here on: what was good enough until now is so still. A change never
    /// brings back what is too old: only a reading does.
    private func change(_ change: (inout Schedule) -> Void) {
        let before = threeReadings
        change(&schedule)
        let now = time.now.awake
        guard let end = dataEnds, end > now else { return }
        dataEnds =
            threeReadings < before ? min(end, now + threeReadings) : end + threeReadings - before
    }

    /// The time in which three readings of the load are missed. It is counted while the Mac is awake: a sleep misses
    /// none. So after a sleep there is still what was read before it, for the moment until the reading that is due at
    /// once.
    private var threeReadings: Duration {
        schedule.interval(of: .load) * Limits.missedReadings
    }

    private func readLoad(at moment: Moment) async {
        guard let load = await load.ask() else { return }
        change { $0.isBusy = load.level >= .busy }
        dataEnds = moment.awake + threeReadings
        stretch.add(load, at: moment)
        lastLoad = (moment.date, load)
        if levelRun?.level != load.level {
            levelRun = LevelRun(level: load.level, start: moment.elapsed)
        }
        tell(.load)
    }

    private func readFreeSpace(at moment: Moment) async {
        let disk = await freeSpace.ask()
        guard !Task.isCancelled else { return }
        dailyHealth.see(disk, at: moment)
        tellFreeSpace()
    }

    private func tellFreeSpace() {
        let disk = Answer(health.disk.map { ShownDisk($0.value) }, isAsked: isHealthAsked)
        guard disk != toldDisk else { return }
        toldDisk = disk
        tell(.disk)
    }

    private func readProcesses(at moment: Moment) async {
        guard let processes = await processes.ask(),
            let usage = meter.usage(of: processes, at: moment.elapsed)
        else { return }
        stretch.usage.append(usage)
        heaviest = usage.heaviest
        tell(.processes)
    }

    private func readServices(at moment: Moment) async {
        let list = await serviceList.ask()
        guard !Task.isCancelled else { return }
        guard let list else {
            if !areServicesAsked {
                areServicesAsked = true
                tell(.services([]))
            }
            return
        }
        // One with a sleep in the middle is of no one time.
        guard time.now.asleep(since: moment) <= Limits.noSleep else { return }
        let (changes, tallies, toTell) = knownServices.take(list, at: moment)
        areServicesRead = true
        areServicesAsked = true
        for change in changes { unwritten[change.id] = change }
        unwrittenTallies.merge(tallies) { $1 }
        tryToWrite {
            try record.add(unwritten.values, tallies: unwrittenTallies)
            unwritten = [:]
            unwrittenTallies = [:]
        }
        if let toTell { tell(.services(toTell)) }
    }

    private func readHealth(at moment: Moment) async {
        let values = HealthValue.allCases.filter { mayAsk(for: $0, at: moment) }
        await healthAskers.ask(for: values) {
            await self.keep($0, at: moment)
        }
        guard !Task.isCancelled else { return }
        isHealthAsked = true
        tellFreeSpace()
        tell(.health)
        noticeHealth()
    }

    /// The battery and the SSD are asked through a slow tool: until it answers, once a day (plan 00, D3; plan 12, D3).
    private func mayAsk(for value: HealthValue, at moment: Moment) -> Bool {
        guard value == .battery || value == .drive else { return true }
        return tryToWrite { try dailyHealth.mayAsk(for: value, at: moment) } ?? false
    }

    private func keep(_ answer: HealthAnswer, at moment: Moment) {
        // A run that was ended in the middle has no answer.
        guard !Task.isCancelled else { return }
        tryToWrite {
            try dailyHealth.keep(answer, at: moment, interval: schedule.interval(of: .health))
        }
        tellFreeSpace()
    }

    /// Writes the row of the stretch that ends now, and begins the next.
    private func closeMinute(at moment: Moment) {
        let closed = stretch
        stretch = Stretch(start: moment, after: closed)
        keep(closed, until: moment)
    }

    private func keep(_ stretch: Stretch, until end: Moment) {
        guard let minute = stretch.row(endingAt: end) else { return }
        lastSleep = nil
        isMinuteLost = true
        tryToWrite {
            // First, so that a full disk gets some room.
            try record.clean(at: end.date)
            try record.add(minute, stretch.usage)
            isMinuteLost = false
            tell(.minute(minute))
        }
    }

    /// Does this with the record. When it cannot be written, that is told, and nothing comes of it.
    @discardableResult
    func tryToWrite<Result>(_ write: () throws -> Result) -> Result? {
        do {
            return try write()
        } catch {
            tell(.notRecorded("\(error)"))
            return nil
        }
    }

    func tell(_ change: Change) {
        for listener in listeners.values { listener.yield(change) }
    }

    // MARK: The questions of a screen

    /// The cores of the Mac, as the last reading of the load had them, also when that is too old to show.
    var cores: Int? { lastLoad?.load.cores }

    /// What was read last. Nothing when there is no data: before the first reading of the load, and after three
    /// readings in a row were missed on the schedule in force, until the next one.
    public var now: Now? {
        let moment = time.now
        guard let lastLoad, let dataEnds, moment.awake < dataEnds else { return nil }
        return Now(
            date: lastLoad.date, load: lastLoad.load,
            levelSince: levelRun?.began(by: moment) ?? lastLoad.date,
            isOnMains: schedule.isOnMains, processes: heaviest)
    }

    /// Says each change as it comes, from now on.
    public func changes() -> AsyncStream<Change> {
        let (changes, listener) = AsyncStream.makeStream(
            of: Change.self, bufferingPolicy: .bufferingNewest(64))
        let id = UUID()
        listeners[id] = listener
        listener.onTermination = { [weak self] _ in
            Task { await self?.forget(id) }
        }
        return changes
    }

    private func forget(_ listener: UUID) {
        listeners[listener] = nil
    }

    /// Every service of the Mac, by label. Nothing before the first reading of them.
    public var services: [KnownService]? {
        areServicesRead ? knownServices.all : nil
    }

    /// One service, without the list of all.
    func service(_ id: ServiceID) -> KnownService? {
        knownServices.service(id)
    }

    /// How many services are not well. Nothing before the first reading of them.
    var unwellServices: UnwellServices? {
        areServicesRead ? knownServices.unwell : nil
    }

    /// Keeps the file of a service that a print has named.
    func note(definition: String, of id: ServiceID) {
        knownServices.note(definition: definition, of: id)
    }

    /// Each value of the health, and the free space of the disk, as it was last read. Those of earlier this day are
    /// there from the start.
    public var health: Health { dailyHealth.latest }

    /// The health of the last days, today among them, the oldest first. A day of which nothing is known is left out.
    public func healthTrend(days: Int) throws -> [HealthDay] {
        try dailyHealth.trend(days: days, until: time.now.date)
    }

    /// What the engine costs, without what is drawn and without the scans, and what gives way for it. Nothing for its
    /// first ten minutes, and when macOS does not say.
    public var cost: EngineCost? {
        thrift.overADay.map { EngineCost(overADay: $0, givesWay: thrift.givesWay) }
    }

    /// How often the record was asked for something, or given something.
    var statementsRun: Int { record.database.statementsRun }

    /// How much there is in the record.
    var recordSize: RecordSize {
        get throws { try record.size() }
    }
}
