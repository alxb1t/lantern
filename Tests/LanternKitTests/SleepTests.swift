import Foundation
import LanternPretend
import Testing

@testable import LanternKit

/// A trial on a Mac that sleeps in these stretches, given in seconds, and that runs one program at half a core, night
/// and day.
private func trial(
    asleep: [Range<Double>], load: @escaping @Sendable (Duration) -> Double? = { _ in 2 },
    onMains: Bool = true
) async throws -> EngineTrial {
    let program = PretendProgram(id: 20, path: "/opt/acme/bin/loom", cores: 0.5)
    return try await EngineTrial(
        time: PretendTime(
            asleep: asleep.map { .seconds($0.lowerBound) ..< .seconds($0.upperBound) }),
        load: load, onMains: { _ in onMains }, processes: { [program].running(at: $0) })
}

extension EngineTrial {
    fileprivate func rows() async throws -> [ClosedRange<Double>] {
        try await minutes().map(seconds)
    }

    /// What is known of a stretch without a row, given in seconds since the start.
    fileprivate func silence(_ stretch: ClosedRange<Double>) async throws -> Silence? {
        let start = time.now.date - time.now.elapsed / .seconds(1)
        return try await engine.silence(
            in: DateInterval(start: start + stretch.lowerBound, end: start + stretch.upperBound))
    }
}

@Test func aNightAsleepIsAGapInTheRecord() async throws {
    let trial = try await trial(asleep: [630..<29_430])

    await trial.run(for: .seconds(29_550))

    let rows = try await trial.rows()
    #expect(rows.first == 0...60)
    // The minute in which it fell asleep has no row, and the first after it begins when it woke up.
    #expect(rows.count == 12)
    #expect(Array(rows.suffix(3)) == [540...600, 29_430...29_490, 29_490...29_550])
    #expect(try await trial.minutes().allSatisfy { $0.load == 2 })

    #expect(try await trial.silence(9_600...10_200) == .asleep)
    #expect(try await trial.silence(600...660) == .asleep)
    #expect(try await trial.silence(29_400...29_430) == .asleep)
    #expect(try await trial.silence(0...600) == nil)
    #expect(try await trial.silence(29_000...29_600) == nil)
    #expect(try await trial.silence(-600...0) == .noRecord)
}

/// What a process used while the Mac slept, or just before, belongs to no minute.
@Test func theCPUTimeOfANightIsNotPutIntoAMinute() async throws {
    let trial = try await trial(asleep: [630..<29_430])

    await trial.run(for: .seconds(29_430))
    #expect(await trial.engine.now?.processes == [])
    await trial.run(for: .seconds(120))

    let loom = try #require(try await trial.engine.cpuTime(over: .day).first)
    #expect(loom.cpuTime == .seconds(12 * 30))
    #expect(loom.over == .seconds(12 * 60))
    #expect(try await trial.processes().map(\.cores) == [0.5])
}

@Test func aSleepOfAFewMinutesHasNoRowEither() async throws {
    // The first is over before the next reading is due.
    let trial = try await trial(asleep: [130..<150, 310..<490])

    await trial.run(for: .seconds(610))

    #expect(
        try await trial.rows()
            == [0...60, 60...120, 180...240, 240...300, 490...550, 550...610])
    #expect(try await trial.processes().map(\.cores) == [0.5])
    #expect(try await trial.silence(320...380) == .asleep)
}

@Test func onBatteryASleepBetweenTwoReadingsHasNoRow() async throws {
    let trial = try await trial(asleep: [400..<520], onMains: false)

    await trial.run(for: .seconds(1_200))

    #expect(try await trial.rows() == [0...300, 600...900, 900...1_200])
    #expect(try await trial.silence(300...600) == .asleep)
}

/// The two clocks are not read in the same instant.
@Test func aSecondBetweenTheClocksIsNoSleep() async throws {
    let trial = try await trial(asleep: [70..<71])

    await trial.run(for: .seconds(180))

    #expect(try await trial.rows() == [0...60, 60...120, 120...180])
}

@Test func whatWasReadBeforeTheSleepIsKept() async throws {
    // A busy load is read each ten seconds.
    let trial = try await trial(asleep: [94..<4_000], load: { $0 < .seconds(1_000) ? 70 : 2 })

    await trial.run(for: .seconds(4_060))

    #expect(try await trial.rows() == [0...60, 60...90, 4_000...4_060])
    #expect(try await trial.minutes().map(\.load) == [70, 70, 2])
}

@Test func aPeakGoesOnOverAShortSleepAndNotOverALongOne() async throws {
    let trial = try await trial(
        asleep: [1_005..<1_200, 2_005..<9_000],
        load: { (.seconds(600)..<(.seconds(9_300))).contains($0) ? 190 : 2 })

    await trial.run(for: .seconds(10_000))

    let peaks = try await trial.engine.peaks(over: .day)
    #expect(peaks.map { trial.seconds(of: $0.stretch) } == [600...2_000, 9_000...9_300])
}

/// macOS wakes up for less than a minute now and then in the night. That is one sleep, and one line in the file.
@Test func aNightWithShortWakesIsOneSleep() async throws {
    let night = stride(from: 600.0, to: 29_400, by: 900).map { $0..<($0 + 860) }
    let folder: TemporaryFolder
    let start: Date
    do {
        let trial = try await trial(asleep: night)
        folder = trial.folder
        start = trial.time.now.date
        await trial.run(for: .seconds(30_000))

        let rows = try await trial.rows()
        #expect(rows.count { $0.upperBound > 600 && $0.lowerBound < 29_300 } == 0)
        for start in stride(from: 600.0, to: 29_300, by: 600) {
            #expect(try await trial.silence(start...(start + 10)) == .asleep)
        }
    }
    try await folder.engineIsGone()
    let kept = try Record(folder: folder.url).asleep(in: DateInterval(start: start, duration: 1e6))
    #expect(kept == [DateInterval(start: start + 600, end: start + 29_360)])
}

/// Asleep on mains, macOS may wake every quarter of a minute for ten seconds, with a sleep of a few seconds between:
/// so it was on the operator's Mac on 2026-12-31. To the one who put it to sleep, that is one sleep. The load was
/// high before it, so the engine read every ten seconds, and each of these sleeps came between two readings.
@Test func aSleepWithAWakeEveryQuarterOfAMinuteIsOneSleep() async throws {
    let wakes = stride(from: 645.0, to: 895, by: 13).map { $0..<($0 + 3) }
    let folder: TemporaryFolder
    let start: Date
    do {
        let trial = try await trial(asleep: [600..<635] + wakes, load: { _ in 190 })
        folder = trial.folder
        start = trial.time.now.date
        await trial.run(for: .seconds(1_100))

        let rows = try await trial.rows()
        #expect(rows.count { $0.upperBound > 600 && $0.lowerBound < 895 } == 0)
        #expect(rows.count { $0.lowerBound >= 895 } == 3)
        #expect(try await trial.silence(700...760) == .asleep)
    }
    try await folder.engineIsGone()
    let kept = try Record(folder: folder.url).asleep(in: DateInterval(start: start, duration: 1e6))
    #expect(kept.map(\.start) == [start + 600])
    // The last of these sleeps is seen with the next reading, at most ten seconds after it.
    #expect(kept.allSatisfy { (895...905).contains($0.end.timeIntervalSince(start)) })
}

@Test(.timeLimit(.minutes(2))) func aSleepIsToldWhenItIsOver() async throws {
    let trial = try await trial(asleep: [600..<1_500])
    await trial.run(for: .seconds(599))

    let told = await trial.told(in: .seconds(901))

    let start = trial.time.now.date - 900
    #expect(told == [.asleep(DateInterval(start: start, duration: 900)), .load])
}

@Test func aWakeThatIsLongEnoughForARowIsNoSleep() async throws {
    let trial = try await trial(asleep: [600..<1_500, 1_630..<2_500])

    await trial.run(for: .seconds(2_500))

    #expect(try await trial.rows().suffix(2) == [1_500...1_560, 1_560...1_620])
    #expect(try await trial.silence(1_500...1_620) == nil)
    #expect(try await trial.silence(1_000...1_100) == .asleep)
    #expect(try await trial.silence(1_700...1_800) == .asleep)
}

/// Lantern did not run, or the Mac was switched off.
@Test func aTimeWithoutTheEngineIsNoSleep() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    do {
        let first = try await EngineTrial(in: folder, time: time)
        await first.run(for: .seconds(600))
    }
    time.pass(.seconds(3_600))
    let second = try await EngineTrial(in: folder, time: time)
    await second.run(for: .seconds(600))

    #expect(try await second.silence(1_200...1_800) == .noRecord)
}

@Test func aClockThatIsSetForwardLeavesATimeWithoutARecord() async throws {
    let trial = try await trial(asleep: [])
    await trial.run(for: .seconds(630))

    trial.time.setClock(by: 3_600)
    await trial.run(for: .seconds(570))

    // Told by the clock as it is now, on which the trial began an hour later.
    #expect(try await trial.rows().map(\.upperBound).contains(-3_000))
    #expect(try await trial.minutes().count == 20)
    #expect(try await trial.minutes().allSatisfy { $0.end.timeIntervalSince($0.start) == 60 })
    #expect(try await trial.silence(-2_400...(-600)) == .noRecord)
    #expect(try await trial.silence(660...1_200) == nil)
}

/// macOS sets its clock right by the time of a server now and then. A few seconds are no time that comes twice.
@Test func aClockThatIsPutBackByAFewSecondsTakesNoRowAway() async throws {
    let trial = try await trial(asleep: [])
    await trial.run(for: .seconds(630))

    for _ in 0..<2 {
        trial.time.setClock(by: -4)
        await trial.run(for: .seconds(300))
    }

    #expect(try await trial.minutes().count == 20)
    #expect(try await trial.engine.cpuTime(over: .day).map(\.cores) == [0.5])
}

/// Then a time comes twice, and the later one counts, also where its minutes lie across the first ones.
@Test func aClockThatIsSetBackLeavesNoTimeTwice() async throws {
    let trial = try await trial(asleep: [], load: { $0 > .seconds(1_800) ? 4 : 3 })
    await trial.run(for: .seconds(1_800))

    trial.time.setClock(by: -1_217)
    await trial.run(for: .seconds(600))

    let minutes = try await trial.minutes()
    for (one, next) in zip(minutes, minutes.dropFirst()) { #expect(one.end <= next.start) }
    #expect(minutes.count { $0.load == 4 } == 10)
    #expect(try await trial.engine.cpuTime(over: .day).map(\.cores) == [0.5])
}
