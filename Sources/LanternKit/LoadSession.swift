import Foundation

/// The Load view for as long as the app lives: what it was told of the engine, and what is chosen on its chart. It says
/// what the view shows each time that this is new.
///
/// A choice shows at once. What ran then is asked of the engine, and until it has answered the list of the choice before
/// stays where it was.
@MainActor
public final class LoadSession {
    private let engine: Engine?
    private let clock: @MainActor () -> ClockStyle
    private let ask: @Sendable (LoadChoice) async -> LoadAnswer
    private let show: @MainActor (LoadContent) -> Void

    private var day: LoadDay?
    private var now: Now?
    private var choice: LoadChoice?
    private var answer: LoadAnswer?
    /// The load that the chart showed for the choice when it was made.
    private var seen: Double?
    /// The peak of a notification that was clicked on, until a day is there to find it on.
    private var clicked: LoadChoice?
    /// How many are following: a day is up to date only while one is.
    private var followers = 0
    /// Whether the day has arrived since the view is followed. Until then it is the one of the last time.
    private var isDayCurrent = false
    /// Whether a view is followed at this moment.
    var isFollowed: Bool { followers > 0 }
    /// The number of the last question. An answer to one before it is too late.
    private var asked = 0
    private var asking: [Int: Task<Void, Never>] = [:]
    private var shown: LoadContent?

    public convenience init(
        _ app: AppEngine, clock: @escaping @MainActor () -> ClockStyle = { .system },
        show: @escaping @MainActor (LoadContent) -> Void
    ) {
        let engine = app.engine
        self.init(
            app, clock: clock,
            ask: { choice in
                guard let engine else { return LoadAnswer(choice: choice, silence: .noRecord) }
                return await engine.answer(to: choice)
            }, show: show)
    }

    /// For the tests: with other answers.
    init(
        _ app: AppEngine, clock: @escaping @MainActor () -> ClockStyle,
        ask: @escaping @Sendable (LoadChoice) async -> LoadAnswer,
        show: @escaping @MainActor (LoadContent) -> Void
    ) {
        engine = app.engine
        self.clock = clock
        self.ask = ask
        self.show = show
    }

    /// Lasts for as long as the Load view is seen, until its task is cancelled. It asks for no more reading: that the
    /// window does, which follows too. The load now and its processes are new at each reading; the day is read from
    /// the record when a row or a sleep was written, at the start, and when the data ends or comes back.
    public func follow() async {
        guard let engine else {
            arrive(LoadDay(at: Date()))
            return tell()
        }
        followers += 1
        defer {
            followers -= 1
            if followers == 0 { isDayCurrent = false }
        }
        let changes = await engine.changes()
        let first = await engine.loadDay
        let firstNow = await engine.now
        guard !Task.isCancelled else { return }
        now = firstNow
        arrive(first)
        isDayCurrent = true
        tell()
        for await change in changes {
            let isRecorded: Bool
            switch change {
            case .minute, .asleep: isRecorded = true
            case .load, .processes, .noData: isRecorded = false
            case .power, .services, .health, .disk, .scan, .notRecorded, .givesWay: continue
            }
            let next = await engine.now
            var new: LoadDay?
            if isRecorded || (next == nil) != (now == nil) { new = await engine.loadDay }
            guard !Task.isCancelled else { return }
            now = next
            if let new { arrive(new) }
            tell()
        }
    }

    /// What the user does about the choice. Before there is anything to show there is nothing to choose.
    public func take(_ step: LoadStep) {
        guard let day else { return }
        let next = day.choice(after: step, from: choice)
        clicked = nil
        guard next != choice else { return }
        choice = next
        seen = next.flatMap { day.load(of: $0) }
        askAgain()
        tell()
    }

    /// Chooses the peak that lies in this stretch, whole, as a click on a notification does: now while the view is
    /// followed and has its day, and else as soon as it is there. One that has left the chart chooses nothing.
    public func open(peak stretch: DateInterval) {
        clicked = LoadChoice(stretch: stretch, isPeak: true)
        guard isDayCurrent, let day else { return }
        arrive(day)
        tell()
    }

    /// The view is left, or the window closes: the choice is not remembered, and nothing that was said is taken to be
    /// on screen still. Who showed it drops it.
    public func leave() {
        take(.clear)
        clicked = nil
        shown = nil
    }

    /// Waits until every question is answered.
    func settled() async {
        while let task = asking.values.first { await task.value }
    }

    /// A new day: the choice stays at its time, and what ran then may be more than it was. A click that waited for a day
    /// takes the place of the choice.
    private func arrive(_ new: LoadDay) {
        day = new
        guard let wanted = clicked ?? choice else { return }
        choice = new.kept(wanted)
        if clicked != nil { seen = choice.flatMap { new.load(of: $0) } }
        clicked = nil
        askAgain()
    }

    private func askAgain() {
        asked += 1
        guard let choice else {
            answer = nil
            return
        }
        let number = asked
        asking[number] = Task { [weak self, ask] in
            let answer = await ask(choice)
            self?.take(answer, to: number)
        }
    }

    private func take(_ new: LoadAnswer, to number: Int) {
        asking[number] = nil
        guard number == asked else { return }
        answer = new
        tell()
    }

    private func tell() {
        guard let day else { return }
        let content = LoadContent(
            day, now, clock: clock(), choice: choice, answer: answer, seen: seen)
        guard content != shown else { return }
        shown = content
        show(content)
    }
}
