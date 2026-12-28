import Foundation

/// Reads the Mac on its schedule, keeps the history in its folder, and answers what a screen asks.
///
/// `run` does the work, for as long as its task lives. All else can be asked at any time.
public actor Engine {
    /// What has changed, for who shows it: the new value is asked for.
    public enum Change: Equatable, Sendable {
        case load
        /// Three readings of the load were missed. The next `load` ends it.
        case noData
        case processes
        /// The services were read, and something of them is new. With those that are in another state than before, or
        /// that are there for the first time.
        case services([KnownService])
        /// The health was read: all of it that is due and that answers.
        case health
        /// A row was added to the record.
        case minute(Minute)
        /// The Mac slept in this stretch. One that begins where an earlier one began takes its place.
        case asleep(DateInterval)
        /// A row could not be written, for this reason, such as a full disk. The next one is tried all the same.
        case notRecorded(String)
        /// The engine costs too much, and its schedule gives way so far; or nothing gives way any more.
        case givesWay(GivingWay?)
    }

    private let time: any EngineTime
    /// How long a test waits for any reading. Nothing for the limits that the app goes by.
    private let patience: Duration?
    private let record: Record
    private let load: Asker<Load>
    private let processes: Asker<[RunningProcess]>
    private let power: Asker<Power>
    private let serviceList: Asker<ServiceList>
    private let healthAskers: HealthAskers
    private let ownCost: Asker<Cost>

    private var schedule: Schedule
    private var meter = CPUMeter()
    private var thrift = Thrift()
    /// Whether a screen was open since the last look at the cost.
    private var hadScreen = false
    private var stretch: Stretch
    private var lastTick: Moment
    /// The last sleep, as long as no row came after it.
    private var lastSleep: DateInterval?
    /// When the old rows were last deleted, by `Moment.elapsed`.
    private var lastCleaning: Duration?
    private var pause: Task<Void, any Error>?
    private var listeners: [UUID: AsyncStream<Change>.Continuation] = [:]

    private var lastLoad: (date: Date, load: Load)?
    /// Until when that is good enough to show, by `Moment.awake`. Nothing when it is not any more.
    private var dataEnds: Duration?
    /// What used the CPU between the last two readings of the processes.
    private var heaviest: [ProcessUse] = []

    /// The errands that take their time, beside the round of the others: nothing waits for them.
    private var beside: [Errand: Task<Void, Never>] = [:]
    private var knownServices: KnownServices
    private var areServicesRead = false
    private var dailyHealth: DailyHealth
    /// The newest changes that could not be written yet.
    private var unwritten: [ServiceID: ServiceChange] = [:]

    /// Opens the record in this folder, and makes the folder when it is not there. It throws a `RecordError` when
    /// the record is not one that it can go on with.
    public init(mac: Mac, folder: URL, time: any EngineTime = SystemTime()) throws {
        try self.init(mac: mac, folder: folder, time: time, patience: nil)
    }

    /// For the tests: with another limit for a reading, one for the size of the record, and another place for the days
    /// of the health.
    init(
        mac: Mac, folder: URL, time: any EngineTime, patience: Duration?, mostPages: Int? = nil,
        timeZone: TimeZone = .autoupdatingCurrent
    ) throws {
        self.time = time
        self.patience = patience
        record = try Record(folder: folder, mostPages: mostPages)
        load = Asker(mac.load)
        processes = Asker(mac.processes)
        power = Asker(mac.power)
        serviceList = Asker(ServiceListReader(mac))
        healthAskers = HealthAskers(mac)
        ownCost = Asker(mac.cost)
        knownServices = KnownServices(
            changes: try record.newestChanges(), lastSeen: try record.lastMinute()?.end)
        let start = time.now
        dailyHealth = try DailyHealth(record: record, timeZone: timeZone, now: start.date)
        schedule = Schedule(start: start.elapsed)
        stretch = Stretch(start: start)
        lastTick = start
    }

    // MARK: The work

    /// Reads and records until its task is cancelled.
    public func run() async {
        await goRound()
        for task in beside.values { task.cancel() }
        await settle()
    }

    /// Waits until nothing is at work beside the round.
    func settle() async {
        for task in beside.values { await task.value }
    }

    private func goRound() async {
        await weigh(at: time.now)
        while !Task.isCancelled {
            await tick()
            let next = nextTick
            let tolerance = schedule.interval(of: .load) * Limits.lateness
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

    /// Whether the popover or the window is open: then the Mac is read more often, and at once.
    public func setScreenOpen(_ isOpen: Bool) {
        change { $0.isScreenOpen = isOpen }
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
        if due.contains(.load) { await read(due, at: moment) }
        if due.contains(.record), !Task.isCancelled {
            closeMinute(at: moment)
            await weigh(at: moment)
        }
        if let end = dataEnds, end <= time.now.awake {
            dataEnds = nil
            tell(.noData)
        }
    }

    /// Looks at what the engine costs, and has the schedule give way when that is too much, or no more.
    private func weigh(at moment: Moment) async {
        guard let cost = await ownCost.ask(patience: patience ?? Limits.patience) else { return }
        thrift.take(cost.cpuTime, at: moment.awake, hadScreen: hadScreen)
        hadScreen = schedule.isScreenOpen
        guard schedule.givesWay != thrift.givesWay else { return }
        change { $0.givesWay = thrift.givesWay }
        tell(.givesWay(thrift.givesWay))
    }

    private func read(_ due: Set<Errand>, at moment: Moment) async {
        // All at the same time, so that one that hangs keeps no other waiting.
        await withDiscardingTaskGroup { group in
            group.addTask { await self.readPower() }
            group.addTask { await self.readLoad(at: moment) }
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
        meter = CPUMeter()
        heaviest = []
        knownServices.noticeGap()
        schedule.begin(at: moment.elapsed)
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
        do {
            try record.add(asleep: asleep)
            tell(.asleep(asleep))
        } catch {
            tell(.notRecorded("\(error)"))
        }
    }

    private func readPower() async {
        guard let power = await power.ask(patience: patience ?? Limits.patience) else { return }
        change { $0.isOnMains = power.isOnMains }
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
        guard let load = await load.ask(patience: patience ?? Limits.patience) else { return }
        change { $0.isBusy = load.level >= .busy }
        dataEnds = moment.awake + threeReadings
        stretch.add(load, at: moment)
        lastLoad = (moment.date, load)
        tell(.load)
    }

    private func readProcesses(at moment: Moment) async {
        guard let processes = await processes.ask(patience: patience ?? Limits.patience),
            let usage = meter.usage(of: processes, at: moment.elapsed)
        else { return }
        stretch.usage.append(usage)
        heaviest = usage.heaviest
        tell(.processes)
    }

    private func readServices(at moment: Moment) async {
        guard
            let list = await serviceList.ask(patience: patience ?? Limits.patienceWithServices),
            // One with a sleep in the middle is of no one time.
            time.now.asleep(since: moment) <= Limits.noSleep
        else { return }
        let (changes, isNew) = knownServices.take(list, at: moment)
        areServicesRead = true
        for change in changes { unwritten[change.id] = change }
        do {
            try record.add(unwritten.values)
            unwritten = [:]
        } catch {
            tell(.notRecorded("\(error)"))
        }
        if isNew {
            let changed = Set(changes.map(\.id))
            tell(.services(knownServices.all.filter { changed.contains($0.id) }))
        }
    }

    private func readHealth(at moment: Moment) async {
        let values = HealthValue.allCases.filter { mayAsk(for: $0, at: moment) }
        await healthAskers.ask(for: values, patience: patience ?? Limits.patienceWithHealth) {
            await self.keep($0, at: moment)
        }
        if !Task.isCancelled { tell(.health) }
    }

    /// The battery and the SSD are asked through a slow tool: once a day (plan 00, D3).
    private func mayAsk(for value: HealthValue, at moment: Moment) -> Bool {
        guard value == .battery || value == .drive else { return true }
        do {
            return try dailyHealth.askOnceADay(for: value, at: moment)
        } catch {
            tell(.notRecorded("\(error)"))
            return false
        }
    }

    private func keep(_ answer: HealthAnswer, at moment: Moment) {
        // A run that was ended in the middle has no answer.
        guard !Task.isCancelled else { return }
        do {
            try dailyHealth.keep(
                answer, at: moment, interval: schedule.interval(of: .health))
        } catch {
            tell(.notRecorded("\(error)"))
        }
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
        do {
            // First, so that a full disk gets some room.
            try clean(at: end)
            try record.add(minute, stretch.usage)
            tell(.minute(minute))
        } catch {
            tell(.notRecorded("\(error)"))
        }
    }

    /// Deletes what is too old, with the first row after a start and then once a day.
    private func clean(at moment: Moment) throws {
        if let lastCleaning, moment.elapsed - lastCleaning < Limits.cleaning { return }
        try record.deleteRows(before: moment.date - Limits.rowsAreKept / .seconds(1))
        lastCleaning = moment.elapsed
    }

    private func tell(_ change: Change) {
        for listener in listeners.values { listener.yield(change) }
    }

    // MARK: The questions of a screen

    /// What was read last. Nothing when there is no data: before the first reading of the load, and after three
    /// readings in a row were missed on the schedule in force, until the next one.
    public var now: Now? {
        guard let lastLoad, let dataEnds, time.now.awake < dataEnds else { return nil }
        return Now(
            date: lastLoad.date, load: lastLoad.load, isOnMains: schedule.isOnMains,
            processes: heaviest)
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

    /// The rows of the last hour, day or week, the oldest first.
    public func minutes(over span: Span) throws -> [Minute] {
        try record.minutes(in: interval(of: span))
    }

    /// The rows that lie in this stretch, or partly in it, the oldest first.
    public func minutes(in stretch: DateInterval) throws -> [Minute] {
        try record.minutes(in: stretch)
    }

    /// When the record begins: `History starts today at 13:44`. Nothing before the first row.
    public func historyBegan() throws -> Date? {
        try record.firstMinute()?.start
    }

    /// Why this stretch has no row. Nothing when it has one.
    public func silence(in stretch: DateInterval) throws -> Silence? {
        guard try record.minutes(in: stretch).isEmpty else { return nil }
        return try record.asleep(in: stretch).isEmpty ? .noRecord : .asleep
    }

    /// The peaks of the last hour, day or week, the oldest first.
    public func peaks(over span: Span) throws -> [Peak] {
        try peaks(in: interval(of: span))
    }

    /// The peaks that lie in this stretch, or partly in it, the oldest first. Each is whole, also when it began
    /// before. They are found in the rows, so the newest is as long as these say.
    public func peaks(in stretch: DateInterval) throws -> [Peak] {
        let now = time.now.date
        return Peak.peaks(in: try record.overloadedMinutes(until: now), seenAt: now)
            .filter { $0.stretch.start < stretch.end && $0.stretch.end > stretch.start }
    }

    /// What used the CPU in this stretch, a moment's or a peak's: each process at its highest, the heaviest first.
    public func processes(in stretch: DateInterval) throws -> [ProcessUse] {
        try record.highest(in: stretch)
    }

    /// The CPU time that each process used over the last hour, day or week, the most first. It is added up from the
    /// rows, which hold the heaviest of each minute: a small, steady process reads low.
    public func cpuTime(over span: Span) throws -> [ProcessUse] {
        try record.total(in: interval(of: span))
    }

    /// Every service of the Mac, by label. Nothing before the first reading of them.
    public var services: [KnownService]? {
        areServicesRead ? knownServices.all : nil
    }

    /// Each value of the health, and the free space of the disk, as it was last read. Those of earlier this day are there
    /// from the start.
    public var health: Health { dailyHealth.latest }

    /// The health of the last days, today among them, the oldest first. A day of which nothing is known is left out.
    public func healthTrend(days: Int) throws -> [HealthDay] {
        try dailyHealth.trend(days: days, until: time.now.date)
    }

    /// The state of a view: the worst that is in it. Nothing when nothing is known of it.
    public func status(of view: Topic) -> Status? {
        switch view {
        case .load: now?.load.level.status
        case .hogs: services?.map(\.state.status).max()
        case .disk: health.status(of: .disk)
        case .health: health.worst.flatMap(health.status)
        }
    }

    /// What the engine costs, and what gives way for it. Nothing for its first ten minutes, and when macOS does not say.
    public var cost: EngineCost? {
        thrift.overADay.map { EngineCost(overADay: $0, givesWay: thrift.givesWay) }
    }

    /// How much there is in the record.
    var recordSize: RecordSize {
        get throws { try record.size() }
    }

    private func interval(of span: Span) -> DateInterval {
        let now = time.now.date
        return DateInterval(start: now - span.seconds, end: now)
    }
}
