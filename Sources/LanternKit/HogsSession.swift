import Foundation

/// The Hogs view for as long as the app lives: which list and which period are chosen on it, and what it was told of
/// the engine. It says what the view shows each time that this is new.
///
/// A choice shows at once. The list is asked of the record, and until it has answered the one before stays where it was.
@MainActor
public final class HogsSession {
    let engine: Engine?
    let clock: @MainActor () -> ClockStyle
    let actions: (any FileActions)?
    private let date: @MainActor () -> Date
    let pause: @Sendable (Duration) async -> Void
    let announce: @MainActor (String) -> Void
    private let ask: @Sendable (HogsPeriod) async -> HogsDay
    private let show: @MainActor (HogsContent) -> Void

    /// The services, and what of their list is opened, unfolded or made long.
    var listing: ServiceListing {
        didSet { if listing != oldValue { built = nil } }
    }
    /// The list that was built from it: a thousand rows are not built anew when nothing of it has changed.
    private var built: HogsContent.Services? {
        didSet {
            guard let built else { return }
            listedApples = Set(
                built.items.compactMap { item in
                    if case .service(let row) = item, row.owner == .apple { row.id } else { nil }
                })
            // What left the list, as with its group folded, is asked for anew when it is back.
            unread.formIntersection(listedApples)
        }
    }
    /// Those of Apple's that the list had when it was built last.
    private(set) var listedApples: Set<ServiceID> = []
    /// The rows that the view says are on screen, whoever's they are, in the order in which they came.
    var inSight: [ServiceID] = []
    /// Whether the view is seen.
    private(set) var isSeen = false
    /// How often the view was followed.
    private var followings = 0
    /// The number of the last opening. An answer to one before it is too late.
    var openings = 0
    var asking: Task<Void, Never>?
    var copies = 0
    var pausing: [Int: Task<Void, Never>] = [:]
    /// Reads the run counts of Apple's, and the one that did before it was stopped.
    var reading: Task<Void, Never>?
    var readBefore: Task<Void, Never>?
    /// Those of Apple's whose count could not be read: they are not asked for again while the list stays open.
    var unread: Set<ServiceID> = []
    /// Waits to tell of counts that have come in.
    private(set) var telling: Task<Void, Never>?

    /// Both stay until the app ends.
    private(set) var list = HogsList.processes
    private var period = HogsPeriod.day
    private var day: HogsDay?
    /// Whether there is data: then the last bar of each chart is now.
    private var isLit = false
    /// How many rows were written since the record was last asked.
    private var rows = 0
    /// The number of the last question. An answer to one before it is too late.
    private var asked = 0
    private var questions: [Int: Task<Void, Never>] = [:]
    private var shown: HogsContent?

    public convenience init(
        _ app: AppEngine, actions: (any FileActions)? = nil,
        clock: @escaping @MainActor () -> ClockStyle = { .system },
        date: @escaping @MainActor () -> Date = { Date() },
        pause: @escaping @Sendable (Duration) async -> Void = { try? await Task.sleep(for: $0) },
        announce: @escaping @MainActor (String) -> Void = { _ in },
        show: @escaping @MainActor (HogsContent) -> Void
    ) {
        let engine = app.engine
        self.init(
            app, actions: actions, clock: clock, date: date, pause: pause, announce: announce,
            ask: { period in
                guard let engine else { return HogsDay(period: period, end: Date()) }
                return await engine.hogs(over: period)
            }, show: show)
    }

    /// For the tests: with other answers.
    init(
        _ app: AppEngine, actions: (any FileActions)? = nil,
        clock: @escaping @MainActor () -> ClockStyle,
        date: @escaping @MainActor () -> Date = { Date() },
        pause: @escaping @Sendable (Duration) async -> Void = { try? await Task.sleep(for: $0) },
        announce: @escaping @MainActor (String) -> Void = { _ in },
        ask: @escaping @Sendable (HogsPeriod) async -> HogsDay,
        show: @escaping @MainActor (HogsContent) -> Void
    ) {
        engine = app.engine
        self.actions = actions
        self.date = date
        self.pause = pause
        self.announce = announce
        listing = ServiceListing(now: date(), home: app.engine?.home ?? "")
        self.clock = clock
        self.ask = ask
        self.show = show
    }

    /// What the view shows now.
    public var content: HogsContent {
        HogsContent(
            list: list, period: period, day: day, isLit: isLit,
            services: list == .services ? listed : nil, clock: clock())
    }

    /// The list of services as it is now.
    var listed: HogsContent.Services? {
        let today = date()
        if !clock().isSameDay(listing.now, today) { listing.now = today }
        if built == nil { built = HogsContent.Services(listing, clock: clock()) }
        return built
    }

    /// Lasts for as long as the Hogs view is seen, until its task is cancelled. It asks for no more reading: that the
    /// window does, which follows too. The record is read when a row or a sleep was written, and at the start.
    public func follow() async {
        followings += 1
        let number = followings
        isSeen = true
        // A later following may have begun before this one is over.
        defer {
            if number == followings {
                isSeen = false
                stopReading()
            }
        }
        // Without an engine nothing reads them.
        if engine == nil { listing.isNotGiven = true }
        tell()
        guard let engine else { return askAgain() }
        let changes = await engine.changes()
        // Whether there was an answer is asked first: one that comes in between is then not taken for none.
        let isAsked = await engine.areServicesAsked
        let services = await engine.services
        let hasData = await engine.now != nil
        guard !Task.isCancelled else { return }
        isLit = hasData
        listing.services = services
        listing.isNotGiven = isAsked && services == nil
        askAgain()
        tell()
        readRuns()
        for await change in changes {
            // One that was handed over as the view was left still comes: it is to put nothing back (plan 12, R7-4).
            guard !Task.isCancelled else { return }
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
            case .services:
                let services = await engine.services
                guard !Task.isCancelled else { return }
                listing.services = services
                listing.isNotGiven = services == nil
                tell()
                readRuns()
            case .processes, .power, .health, .disk, .scan, .notRecorded, .givesWay: continue
            }
        }
    }

    public func choose(_ list: HogsList) {
        guard list != self.list else { return }
        self.list = list
        // The list of services is left: opened anew it asks for all that it has no count of.
        unread = []
        askAgain()
        tell()
        readRuns()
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
        stopReading()
        telling?.cancel()
        telling = nil
        openings += 1
        copies += 1
        listing = ServiceListing(now: date(), home: listing.home)
        listedApples = []
        // Its rows are on no screen, also when it does not say so: a view that comes again names those that it builds.
        inSight = []
        unread = []
    }

    /// Waits until every question is answered.
    func settled() async {
        while let task = questions.values.first { await task.value }
        await asking?.value
        await reading?.value
    }

    /// A week has so many rows that adding them up takes over 50 ms: it is asked for less often.
    private var rowsForAnAnswer: Int { period == .day ? 1 : 5 }

    /// The services have nothing to ask the record.
    private func askAgain() {
        guard list == .processes else { return }
        rows = 0
        asked += 1
        let number = asked
        questions[number] = Task { [weak self, ask, period] in
            let day = await ask(period)
            self?.take(day, to: number)
        }
    }

    private func take(_ new: HogsDay, to number: Int) {
        questions[number] = nil
        guard number == asked else { return }
        day = new
        tell()
    }

    /// Tells of what comes in one by one, at most twice a second: the list of a thousand rows is built for each telling.
    func tellSoon() {
        guard telling == nil else { return }
        telling = Task { [weak self, pause] in
            await pause(.milliseconds(500))
            // Cancelled: the view was left, and nothing of it is to be told.
            guard !Task.isCancelled else { return }
            self?.telling = nil
            self?.tell()
        }
    }

    func tell() {
        let content = content
        guard content != shown else { return }
        shown = content
        show(content)
    }
}
