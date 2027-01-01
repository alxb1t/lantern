import Foundation
import LanternPretend
import Testing

@testable import LanternKit

// The limits of the load: plan 10, D1 and D2, and *Done when*, "The load".

private let morning = Date(timeIntervalSince1970: 1_798_714_800)

private func load(_ oneMinute: Double, cores: Int = 10) -> Load {
    Load(oneMinute: oneMinute, fiveMinutes: 1, fifteenMinutes: 1, cores: cores)
}

/// Busy from 6 times the cores, overloaded above 13 times.
@Test(arguments: [
    (10, 59.9, LoadLevel.calm), (10, 60, .busy), (10, 130, .busy), (10, 130.1, .overloaded),
    (8, 47.9, .calm), (8, 48, .busy), (8, 104, .busy), (8, 104.1, .overloaded),
])
func theLevelsBeginAtSixAndAboveThirteenTimesTheCores(
    cores: Int, oneMinute: Double, level: LoadLevel
) {
    #expect(load(oneMinute, cores: cores).level == level)
}

@Test(.timeLimit(.minutes(2)), arguments: [(130.0, false), (130.1, true)])
func aLoadJustAboveTheLimitIsMarkedEverywhereAndOneAtItNowhere(
    oneMinute: Double, isOver: Bool
) async throws {
    let trial = try await EngineTrial(load: { _ in oneMinute })
    var rule = IconRule()
    for change in await trial.told(in: .seconds(1)) { await rule.follow(change, of: trial.engine) }
    let now = try #require(await trial.engine.now)
    let popover = PopoverContent(await trial.engine.overview, clock: PopoverScene.clock)
    let window = LoadContent(
        LoadDay(at: morning, cores: 10), now, clock: PopoverScene.clock)

    #expect(await trial.engine.overview.status(of: .load) == (isOver ? .watch : .ok))
    #expect(rule.icon.look == (isOver ? .overloaded : .busy))
    #expect(rule.icon.label == (isOver ? "Lantern, overloaded" : "Lantern, load busy"))
    let row = try #require(popover.rows.first)
    #expect(row.value.last == (isOver ? .marked(.watch, "overloaded") : .soft("busy")))
    #expect(window.figure?.mark == (isOver ? .watch : nil))
}
