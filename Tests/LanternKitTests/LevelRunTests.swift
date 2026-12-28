import Foundation
import LanternPretend
import Testing

@testable import LanternKit

/// Since when the load has its level, in seconds since the trial began.
private func levelBegan(in trial: EngineTrial) async throws -> Double {
    let since = try #require(await trial.engine.now).levelSince
    return since.timeIntervalSince(trial.time.now.date) + trial.time.now.elapsed / .seconds(1)
}

/// The loads one after the other, each from this second on.
private func loads(_ steps: (from: Double, load: Double)...) -> @Sendable (Duration) -> Double? {
    { time in steps.last { .seconds($0.from) <= time }?.load }
}

@Test func aLevelBeganWithItsFirstReading() async throws {
    let trial = try await EngineTrial(load: loads((0, 2), (100, 7), (190, 12)))

    await trial.run(for: .seconds(60))
    #expect(try await levelBegan(in: trial) == 0)

    // The load is read once a minute while it is calm.
    await trial.run(for: .seconds(110))
    #expect(try await levelBegan(in: trial) == 120)

    // And each ten seconds from then on.
    await trial.run(for: .seconds(400))
    #expect(try await levelBegan(in: trial) == 190)
}

@Test func aLevelThatWasLeftForOneReadingBeginsAnew() async throws {
    let trial = try await EngineTrial(load: loads((0, 12), (300, 9), (310, 12)))

    await trial.run(for: .seconds(400))

    #expect(try await levelBegan(in: trial) == 310)
}

@Test func afterASleepALevelBeginsAnew() async throws {
    let trial = try await EngineTrial(
        time: PretendTime(asleep: [.seconds(605) ..< .seconds(4_000)]), load: { _ in 12 })

    await trial.run(for: .seconds(4_100))

    #expect(try await levelBegan(in: trial) == 4_000)
}

@Test func afterMissedReadingsALevelBeginsAnew() async throws {
    let trial = try await EngineTrial(load: {
        (.seconds(300)..<(.seconds(420))).contains($0) ? nil : 12
    })

    await trial.run(for: .seconds(600))

    #expect(try await levelBegan(in: trial) == 420)
}

/// The time on the wall is what the user reads: when somebody sets it, the moment is told by the new one.
@Test func aClockThatIsSetMovesTheTimeOfALevelToo() async throws {
    let trial = try await EngineTrial(load: { _ in 7 })
    await trial.run(for: .seconds(600))

    trial.time.setClock(by: 3_600)

    #expect(try await levelBegan(in: trial) == 0)
}

/// The load of a first engine, and since when a second one says that the level holds. The second one starts this many
/// seconds after the end of the first, which is at 600, and reads one load.
private func levelBeganAfterAStart(
    _ first: @escaping @Sendable (Duration) -> Double?, then second: Double,
    pause: Double = 20, asleep: [Range<Duration>] = []
) async throws -> Double {
    let folder = try TemporaryFolder()
    let time = PretendTime(asleep: asleep)
    do {
        let trial = try await EngineTrial(in: folder, time: time, load: first)
        await trial.run(for: .seconds(600))
    }
    time.pass(.seconds(pause))
    let trial = try await EngineTrial(in: folder, time: time, load: { _ in second })
    await trial.run(for: .seconds(1))
    return try await levelBegan(in: trial)
}

@Test func afterAStartAnOverloadGoesOnFromTheRecord() async throws {
    // Read at 240 for the first time, over several rows.
    #expect(try await levelBeganAfterAStart(loads((0, 2), (230, 12)), then: 13) == 240)
    // It was already so when the record began.
    #expect(try await levelBeganAfterAStart({ _ in 12 }, then: 13) == 0)
}

@Test func afterAStartABusyTimeGoesOnFromTheRecord() async throws {
    #expect(try await levelBeganAfterAStart(loads((0, 2), (230, 7)), then: 7) == 240)
    #expect(try await levelBeganAfterAStart(loads((0, 12), (330, 7)), then: 7) == 330)
    #expect(try await levelBeganAfterAStart(loads((0, 7)), then: 7) == 0)
}

@Test func afterAStartAnotherLevelBeginsAnew() async throws {
    #expect(try await levelBeganAfterAStart({ _ in 12 }, then: 7) == 620)
    #expect(try await levelBeganAfterAStart({ _ in 7 }, then: 12) == 620)
    #expect(try await levelBeganAfterAStart(loads((0, 12), (590, 7)), then: 12) == 620)
}

@Test func afterALongPauseOrASleepNothingGoesOnFromTheRecord() async throws {
    #expect(try await levelBeganAfterAStart({ _ in 12 }, then: 12, pause: 179) == 0)
    #expect(try await levelBeganAfterAStart({ _ in 12 }, then: 12, pause: 181) == 781)
}

/// A gap between two rows is a time that nobody saw.
@Test func afterAStartALevelGoesBackToTheLastSleepAtMost() async throws {
    let began = try await levelBeganAfterAStart(
        { _ in 12 }, then: 12, asleep: [.seconds(130) ..< .seconds(300)])
    #expect(began == 300)
}
