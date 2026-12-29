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
    #expect(selection.detail == "16 min, up to 18.9")
    await shown.end()
}

/// The view was seen before the overload, and is seen again: its day of then is not the one to look in.
@MainActor
@Test(.timeLimit(.minutes(1)))
func aClickBeforeTheViewHasItsNewDayStillChoosesThePeak() async throws {
    let trial = try await NoticeTrial(busy: [600..<1_560])
    await trial.run(until: 300)
    let shown = Shown(trial.engine)
    shown.follow()
    try await shown.wait { _ in true }
    await shown.end()
    shown.session.leave()
    await trial.run(until: 900)
    let sent = try #require(trial.center.sent.first)
    guard case .peak(let stretch) = sent.target else {
        Issue.record("The notification opens no peak")
        return
    }

    shown.follow()
    // It follows, and waits for its day.
    while shown.session.followers == 0 { await Task.yield() }
    shown.session.open(peak: stretch)
    let selection = try await shown.selection()

    #expect(selection.title == "Peak, 11:10 to 11:15")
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
