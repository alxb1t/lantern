import Foundation
import LanternPretend
import Testing

@testable import LanternKit

// A click on the overload notification chooses that peak in Load: plan 07, *Done when*. The overload of the trial goes
// from 11:10 to 11:26, and is told at 11:15.

/// What the Load view was told last, on an engine that has run.
@MainActor
private final class Shown {
    private(set) var content: LoadContent?
    private var following: Task<Void, Never>?
    private(set) lazy var session = LoadSession(
        AppEngine { engine }, clock: { ClockStyle(has24Hours: true, timeZone: .gmt) },
        show: { [weak self] in self?.content = $0 })
    private let engine: Engine

    init(_ engine: Engine) { self.engine = engine }

    var title: String? { content?.selection?.title }

    /// The view is seen from now on.
    func follow() {
        following = Task { [session] in await session.follow() }
    }

    /// Clicks as soon as the view is followed, and before anything else of the main thread has had its turn.
    func clickWhileNoDayHasCome(on stretch: DateInterval) async throws {
        while session.followers == 0 {
            try Task.checkCancellation()
            await Task.yield()
        }
        session.open(peak: stretch)
    }

    func wait(until isSo: (LoadContent) -> Bool) async throws {
        while !(content.map(isSo) ?? false) { try await Task.sleep(for: .milliseconds(5)) }
    }

    /// Waits until the choice and what ran then are there.
    func selection() async throws -> LoadContent.Selection {
        try await wait { $0.selection?.rows != nil }
        return try #require(content?.selection)
    }

    func end() async {
        following?.cancel()
        await following?.value
    }
}

/// Holds the engine at work until it is opened.
private final class Gate: Sendable {
    private let semaphore = DispatchSemaphore(value: 0)
    private let held = Counter()

    var isHeld: Bool { held.value > 0 }

    func wait() {
        held.add()
        semaphore.wait()
    }

    func open() { semaphore.signal() }
}

extension Engine {
    fileprivate func hold(at gate: Gate) { gate.wait() }
}

/// The engine after it has run to this second, and the target of what it has told.
private func told(until seconds: Double) async throws -> (NoticeTrial, DateInterval) {
    let trial = try await NoticeTrial(busy: [600..<1_560])
    await trial.run(until: seconds)
    let sent = try #require(await trial.sent.first)
    guard case .peak(let stretch) = sent.target else {
        Issue.record("The notification opens no peak")
        return (trial, DateInterval())
    }
    return (trial, stretch)
}

@Test(.timeLimit(.minutes(1)))
func aClickChoosesThePeakAlsoWhenTheViewWasNotOpen() async throws {
    let (trial, stretch) = try await told(until: 900)
    let shown = await Shown(trial.engine)

    await shown.session.open(peak: stretch)
    await shown.follow()
    let selection = try await shown.selection()

    #expect(selection.title == "Peak, 11:10 to 11:15")
    #expect(selection.isOverloaded)
    #expect(selection.rows?.map(\.name) == ["loom"])
    await shown.end()
}

@Test(.timeLimit(.minutes(1)))
func aClickChoosesThePeakWholeAlsoWhenItHasGrownSince() async throws {
    let (trial, stretch) = try await told(until: 2_400)
    let shown = await Shown(trial.engine)
    await shown.follow()
    try await shown.wait { _ in true }

    // The view is open already.
    await shown.session.open(peak: stretch)
    let selection = try await shown.selection()

    #expect(selection.title == "Peak, 11:10 to 11:26")
    #expect(selection.detail == "16 min, up to 189")
    await shown.end()
}

@Test(.timeLimit(.minutes(1)))
func aClickOnAPeakThatHasLeftTheChartChoosesNothing() async throws {
    let (trial, stretch) = try await told(until: 90_000)
    let shown = await Shown(trial.engine)
    await shown.follow()
    try await shown.wait { _ in true }
    await shown.session.take(.bar(100))
    #expect(await shown.title != nil)

    await shown.session.open(peak: stretch)

    #expect(await shown.title == nil)
    await shown.end()
}

/// The view is left, or another choice is made, before the day has arrived: the click is over.
@Test(.timeLimit(.minutes(1)))
func aClickThatTheViewWasLeftAfterChoosesNothingLater() async throws {
    let (trial, stretch) = try await told(until: 900)
    let shown = await Shown(trial.engine)

    await shown.session.open(peak: stretch)
    await shown.session.leave()
    await shown.follow()
    try await shown.wait { _ in true }

    #expect(await shown.title == nil)
    await shown.end()
}

/// The view was open before, is opened again, and the click comes before its new day has: the old day, which has not
/// got the peak, is not asked.
@Test(.timeLimit(.minutes(1)))
func aClickWaitsForTheNewDayOfAViewThatIsOpenedAgain() async throws {
    let trial = try await NoticeTrial(busy: [600..<1_560])
    await trial.run(until: 300)
    let shown = await Shown(trial.engine)
    await shown.follow()
    try await shown.wait { _ in true }
    await shown.end()
    await trial.run(until: 900)
    guard case .peak(let stretch) = try #require(await trial.sent.first).target else {
        Issue.record("The notification opens no peak")
        return
    }

    // The engine is busy, so that the view cannot get its day.
    let gate = Gate()
    let held = Task { await trial.engine.hold(at: gate) }
    while !gate.isHeld {
        try Task.checkCancellation()
        await Task.yield()
    }
    await shown.follow()
    try await shown.clickWhileNoDayHasCome(on: stretch)
    gate.open()
    await held.value
    let selection = try await shown.selection()

    #expect(selection.title == "Peak, 11:10 to 11:15")
    await shown.end()
}
