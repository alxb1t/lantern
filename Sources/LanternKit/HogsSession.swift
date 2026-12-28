import Foundation

/// The Hogs view for as long as the app lives: which list and which period are chosen on it, and what it was told of
/// the engine. It says what the view shows each time that this is new.
///
/// A choice shows at once. The list is asked of the record, and until it has answered the one before stays where it was.
@MainActor
public final class HogsSession {
    private let engine: Engine?
    private let clock: @MainActor () -> ClockStyle
    private let ask: @Sendable (HogsPeriod) async -> HogsDay
    private let show: @MainActor (HogsContent) -> Void

    /// Both stay until the app ends.
    private var list = HogsList.processes
    private var period = HogsPeriod.day
    private var day: HogsDay?
    /// Whether there is data: then the last bar of each chart is now.
    private var isLit = false
    /// How many rows were written since the record was last asked.
    private var rows = 0
    /// The number of the last question. An answer to one before it is too late.
    private var asked = 0
    private var asking: [Int: Task<Void, Never>] = [:]
    private var shown: HogsContent?

    public convenience init(
        _ app: AppEngine, clock: @escaping @MainActor () -> ClockStyle = { .system },
        show: @escaping @MainActor (HogsContent) -> Void
    ) {
        let engine = app.engine
        self.init(
            app, clock: clock,
            ask: { period in
                guard let engine else { return HogsDay(period: period, end: Date()) }
                return await engine.hogs(over: period)
            }, show: show)
    }

    /// For the tests: with other answers.
    init(
        _ app: AppEngine, clock: @escaping @MainActor () -> ClockStyle,
        ask: @escaping @Sendable (HogsPeriod) async -> HogsDay,
        show: @escaping @MainActor (HogsContent) -> Void
    ) {
        engine = app.engine
        self.clock = clock
        self.ask = ask
        self.show = show
    }

    /// What the view shows now.
    public var content: HogsContent {
        HogsContent(list: list, period: period, day: day, isLit: isLit, clock: clock())
    }

    /// Lasts for as long as the Hogs view is seen, until its task is cancelled. It asks for no more reading: that the
    /// window does, which follows too. The record is read when a row or a sleep was written, and at the start.
    public func follow() async {
        tell()
        guard let engine else { return askAgain() }
        let changes = await engine.changes()
        let hasData = await engine.now != nil
        guard !Task.isCancelled else { return }
        isLit = hasData
        askAgain()
        for await change in changes {
            switch change {
            case .minute:
                rows += 1
                if rows >= rowsForAnAnswer { askAgain() }
            case .asleep: askAgain()
            case .load, .noData:
                let hasData = await engine.now != nil
                guard !Task.isCancelled else { return }
                isLit = hasData
                tell()
            case .processes, .power, .services, .health, .notRecorded, .givesWay: continue
            }
        }
    }

    public func choose(_ list: HogsList) {
        guard list != self.list else { return }
        self.list = list
        askAgain()
        tell()
    }

    public func choose(_ period: HogsPeriod) {
        guard period != self.period else { return }
        self.period = period
        askAgain()
        tell()
    }

    /// The view is left, or the window closes: nothing that was said is taken to be on screen still, and what was read
    /// is dropped, so that no old number is seen again.
    public func leave() {
        asked += 1
        day = nil
        shown = nil
    }

    /// Waits until every question is answered.
    func settled() async {
        while let task = asking.values.first { await task.value }
    }

    /// A week has so many rows that adding them up takes over 50 ms: it is asked for less often.
    private var rowsForAnAnswer: Int { period == .day ? 1 : 5 }

    /// The services have nothing to ask the record.
    private func askAgain() {
        guard list == .processes else { return }
        rows = 0
        asked += 1
        let number = asked
        asking[number] = Task { [weak self, ask, period] in
            let day = await ask(period)
            self?.take(day, to: number)
        }
    }

    private func take(_ new: HogsDay, to number: Int) {
        asking[number] = nil
        guard number == asked else { return }
        day = new
        tell()
    }

    private func tell() {
        let content = content
        guard content != shown else { return }
        shown = content
        show(content)
    }
}
