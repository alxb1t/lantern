import Foundation
import LanternPretend
import Testing

@testable import LanternKit

/// The load of a trial: this one, but nothing in these seconds.
private func load(
    _ load: Double, missing: Range<Double>...
) -> @Sendable (Duration) -> Double? {
    { time in missing.contains { $0.contains(time / .seconds(1)) } ? nil : load }
}

extension EngineTrial {
    /// Runs on, and looks each second whether there is data: gives the seconds since the start without any.
    fileprivate func withoutData(in seconds: Int) async -> [Int] {
        var without: [Int] = []
        for _ in 0..<seconds {
            await run(for: .seconds(1))
            if await engine.now == nil { without.append(Int(time.now.elapsed / .seconds(1))) }
        }
        return without
    }
}

@Test func threeMissedReadingsAreNoDataAndTheNextEndsIt() async throws {
    let trial = try await EngineTrial(load: load(2, missing: 190..<410))

    // Those of 240, 300 and 360 are missed. The one of 420 comes.
    #expect(await trial.withoutData(in: 600) == Array(360..<420))
    // The rows keep to what was read.
    #expect(
        try await trial.minutes().map(trial.seconds).map(\.upperBound) == [
            60, 120, 180, 420, 480, 540, 600,
        ])
}

@Test func twoMissedReadingsAreStillData() async throws {
    let trial = try await EngineTrial(load: load(2, missing: 190..<350))

    #expect(await trial.withoutData(in: 600) == [])
}

@Test func aBusyLoadIsMissedSooner() async throws {
    let trial = try await EngineTrial(load: load(70, missing: 101..<150))

    #expect(await trial.withoutData(in: 200) == Array(130..<150))
}

@Test(.timeLimit(.minutes(2))) func onBatteryThereIsDataBetweenTwoReadingsAlsoWhenTheyComeLate()
    async throws
{
    // As late as macOS may bring them: a tenth of the time between two.
    let trial = try await EngineTrial(
        time: PretendTime(late: .seconds(30)), onMains: { _ in false })

    let told = await trial.told(in: .seconds(6_000))

    #expect(told.count { $0 == .load } == 20)
    #expect(!told.contains(.noData))
}

@Test func onBatteryThreeReadingsAreFifteenMinutes() async throws {
    let trial = try await EngineTrial(load: load(2, missing: 700..<1_600), onMains: { _ in false })

    #expect(await trial.withoutData(in: 2_000) == Array(1_500..<1_800))
}

@Test func withAScreenOpenThreeReadingsAreFifteenSeconds() async throws {
    let trial = try await EngineTrial(load: load(2, missing: 100..<200))
    #expect(await trial.withoutData(in: 58) == [])

    // What was read 58 seconds ago was good enough until now, and the new schedule counts from here.
    await trial.engine.setScreenOpen(true)
    #expect(await trial.engine.now != nil)

    // Read at 95 for the last time.
    #expect(await trial.withoutData(in: 192) == Array(110..<200))
}

@Test func aScreenThatOpensDoesNotBringTheDataBack() async throws {
    let trial = try await EngineTrial(load: load(2, missing: 1..<1_000))
    #expect(await trial.withoutData(in: 200) == Array(180...200))

    await trial.engine.setScreenOpen(true)
    #expect(await trial.engine.now == nil)
    await trial.engine.setScreenOpen(false)
    #expect(await trial.engine.now == nil)
}

/// On battery the last reading may be five minutes old when the plug goes in.
@Test func pullingAndPuttingThePlugIsNoLossOfData() async throws {
    let trial = try await EngineTrial(
        load: load(2, missing: 600..<700), onMains: { $0 > .seconds(400) })

    #expect(await trial.withoutData(in: 1_200) == [])
}

/// What was read before the sleep is the last there is, until the reading that is due at once.
@Test func aSleepIsNoMissedReading() async throws {
    let trial = try await EngineTrial(
        time: PretendTime(asleep: [.seconds(130) ..< .seconds(30_000)]),
        load: load(2, missing: 30_000..<30_100))

    // Awake it is two minutes and ten seconds without a reading.
    await trial.run(for: .seconds(30_000))
    #expect(await trial.withoutData(in: 300) == [])
}

@Test(.timeLimit(.minutes(2))) func noDataIsToldWhenItBegins() async throws {
    // The end of a busy time is read at 80. Then the readings of 120, 180 and 240 are missed, and at 260 it is three
    // minutes: that is between two readings.
    let trial = try await EngineTrial(load: { time in
        switch time / .seconds(1) {
        case 60..<75: 70
        case 90..<310: nil
        default: 2
        }
    })
    await trial.run(for: .seconds(259))

    #expect(await trial.told(in: .seconds(1)) == [.noData])
    #expect(await trial.told(in: .seconds(50)) == [])
    #expect(await trial.told(in: .seconds(60)).first == .load)
}

@Test(.timeLimit(.minutes(2))) func beforeTheFirstReadingNothingIsToldOfNoData() async throws {
    let trial = try await EngineTrial(load: { _ in nil })

    #expect(await !trial.told(in: .seconds(600)).contains(.noData))
    #expect(await trial.engine.now == nil)
}
