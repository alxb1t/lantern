import Foundation

/// Reads the Mac on its schedule, keeps the history in its folder, and answers what a screen asks.
///
/// `run` does the work, for as long as its task lives. All else can be asked at any time.
public actor Engine {
    /// What has changed, for who shows it: the new value is asked for.
    public enum Change: Equatable, Sendable {
        case load
        case processes
        /// A row was added to the record.
        case minute(Minute)
        /// A row could not be written, for this reason, such as a full disk. The next one is tried all the same.
        case notRecorded(String)
    }

    /// What is gathered for the next row.
    private struct Stretch {
        let start: Moment
        /// The highest load.
        var load: Load?
        var usage = Usage()
    }

    private let time: any EngineTime
    private let patience: Duration
    private let record: Record
    private let load: Asker<Load>
    private let processes: Asker<[RunningProcess]>
    private let power: Asker<Power>

    private var schedule: Schedule
    private var meter = CPUMeter()
    private var stretch: Stretch
    private var lastTick: Moment
    private var pause: Task<Void, any Error>?
    private var listeners: [UUID: AsyncStream<Change>.Continuation] = [:]

    private var lastLoad: (date: Date, load: Load)?
    /// What used the CPU between the last two readings of the processes.
    private var heaviest: [ProcessUse] = []

    /// Opens the record in this folder, and makes the folder when it is not there. It throws a `RecordError` when
    /// the record is not one that it can go on with.
    public init(mac: Mac, folder: URL, time: any EngineTime = SystemTime()) throws {
        try self.init(mac: mac, folder: folder, time: time, patience: Limits.patience)
    }

    /// For the tests: with another limit for a reading.
    init(mac: Mac, folder: URL, time: any EngineTime, patience: Duration) throws {
        self.time = time
        self.patience = patience
        record = try Record(folder: folder)
        load = Asker(mac.load)
        processes = Asker(mac.processes)
        power = Asker(mac.power)
        let start = time.now
        schedule = Schedule(start: start.elapsed)
        stretch = Stretch(start: start)
        lastTick = start
    }

    // MARK: The work

    /// Reads and records until its task is cancelled.
    public func run() async {
        while !Task.isCancelled {
            await tick()
            let next = schedule.next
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
        schedule.isScreenOpen = isOpen
        pause?.cancel()
    }

    private func tick() async {
        let moment = time.now
        if moment.elapsed - lastTick.elapsed
            > schedule.interval(of: .record) * Limits.missedReadings
        {
            // Nobody was there for so long: nobody can say which minute what is new belongs to.
            stretch = Stretch(start: moment)
            meter = CPUMeter()
        }
        let due = schedule.take(at: moment.elapsed)
        guard !due.isEmpty else { return }
        lastTick = moment

        // All at the same time, so that one that hangs keeps no other waiting.
        await withDiscardingTaskGroup { group in
            group.addTask { await self.readPower() }
            group.addTask { await self.readLoad(at: moment) }
            if due.contains(.processes) {
                group.addTask { await self.readProcesses(at: moment) }
            }
        }
        if due.contains(.record), !Task.isCancelled { closeMinute(at: moment) }
    }

    private func readPower() async {
        guard let power = await power.ask(patience: patience) else { return }
        schedule.isOnMains = power.isOnMains
    }

    private func readLoad(at moment: Moment) async {
        guard let load = await load.ask(patience: patience) else { return }
        schedule.isBusy = load.level >= .busy
        if load.oneMinute >= stretch.load?.oneMinute ?? 0 { stretch.load = load }
        lastLoad = (moment.date, load)
        tell(.load)
    }

    private func readProcesses(at moment: Moment) async {
        guard let processes = await processes.ask(patience: patience),
            let usage = meter.usage(of: processes, at: moment.elapsed)
        else { return }
        stretch.usage.append(usage)
        heaviest = usage.heaviest
        tell(.processes)
    }

    /// Writes the row of the stretch that ends now, and begins the next. Without a load there is no row.
    private func closeMinute(at moment: Moment) {
        let closed = stretch
        stretch = Stretch(start: moment)
        let length = moment.elapsed - closed.start.elapsed
        guard let load = closed.load, length > .zero else { return }
        let minute = Minute(
            start: (moment.date - length / .seconds(1)).wholeSecond, end: moment.date.wholeSecond,
            load: load.oneMinute, cores: load.cores)
        do {
            try record.add(minute, closed.usage)
            tell(.minute(minute))
        } catch {
            tell(.notRecorded("\(error)"))
        }
    }

    private func tell(_ change: Change) {
        for listener in listeners.values { listener.yield(change) }
    }

    // MARK: The questions of a screen

    /// What was read last. Nothing before the first reading of the load.
    public var now: Now? {
        lastLoad.map { date, load in
            Now(date: date, load: load, isOnMains: schedule.isOnMains, processes: heaviest)
        }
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

    /// What used the CPU in this stretch, a moment's or a peak's: each process at its highest, the heaviest first.
    public func processes(in stretch: DateInterval) throws -> [ProcessUse] {
        try record.highest(in: stretch)
    }

    /// The CPU time that each process used over the last hour, day or week, the most first. It is added up from the
    /// rows, which hold the heaviest of each minute: a small, steady process reads low.
    public func cpuTime(over span: Span) throws -> [ProcessUse] {
        try record.total(in: interval(of: span))
    }

    private func interval(of span: Span) -> DateInterval {
        let now = time.now.date
        return DateInterval(start: now - span.seconds, end: now)
    }
}

extension Date {
    /// As the record keeps it.
    fileprivate var wholeSecond: Date {
        Date(timeIntervalSince1970: timeIntervalSince1970.rounded())
    }
}
