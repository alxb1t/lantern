import Foundation
import LanternPretend
import Testing

@testable import LanternKit

private let morning = Date(timeIntervalSince1970: 1_798_714_800)

/// Seconds after the start of the morning.
private func stretch(_ seconds: ClosedRange<Double>) -> DateInterval {
    DateInterval(start: morning + seconds.lowerBound, end: morning + seconds.upperBound)
}

/// Rows of a minute with these loads, one after the other, on 10 cores. A load above them was so for the whole row.
private func rows(_ loads: [Double], from start: Double = 0) -> [Minute] {
    loads.enumerated().map { place, load in
        let seconds = start + 60 * Double(place)
        return Minute(
            start: morning + seconds, end: morning + seconds + 60, load: load, cores: 10)
    }
}

/// The peaks as they are seen long after.
private func peaks(in rows: [Minute]) -> [Peak] {
    Peak.peaks(in: rows, seenAt: morning + 1_000_000)
}

@Test func aPeakHasItsStartItsEndAndItsHighestLoad() {
    let peaks = peaks(in: rows([40, 90, 135, 189, 140, 130, 30]))

    // Exactly 130 on 10 cores is not above them.
    #expect(peaks == [Peak(stretch: stretch(120...300), load: 189, cores: 10, goesOn: false)])
}

@Test func aLoadThatStaysBelowForFiveMinutesEndsThePeak() {
    let four = peaks(in: rows([140, 140, 3, 3, 3, 3, 150, 150]))
    let five = peaks(in: rows([140, 140, 3, 3, 3, 3, 3, 150, 150]))

    #expect(four.map(\.stretch) == [stretch(0...480)])
    #expect(four.map(\.load) == [150])
    // The end is where the load went below, not five minutes later.
    #expect(five.map(\.stretch) == [stretch(0...120), stretch(420...540)])
    #expect(five.map(\.load) == [140, 150])
}

@Test func aPeakShorterThanTwoMinutesIsNotMarked() {
    #expect(peaks(in: rows([3, 190, 3])) == [])
    #expect(peaks(in: rows([3, 190, 190, 3])).count == 1)
    // Two short ones close together are one that is long enough.
    #expect(peaks(in: rows([3, 190, 3, 3, 190, 3])).map(\.stretch) == [stretch(60...300)])
}

/// Hours without a row: the Mac slept, or nobody read. A peak does not go on through them.
@Test func aPeakEndsWhereNobodySawItForFiveMinutes() {
    let before = rows([190, 190, 190])

    let short = peaks(in: before + rows([190, 190], from: 400))
    let long = peaks(in: before + rows([190, 190], from: 480))

    #expect(short.map(\.stretch) == [stretch(0...520)])
    #expect(long.map(\.stretch) == [stretch(0...180), stretch(480...600)])
}

@Test(arguments: [(180.0, true), (479, true), (480, false)])
func aPeakGoesOnUntilTheLoadWasBelowForFiveMinutes(seconds: Double, goesOn: Bool) {
    let peaks = Peak.peaks(in: rows([190, 190, 190]), seenAt: morning + seconds)

    #expect(peaks.map(\.goesOn) == [goesOn])
    #expect(peaks.map(\.stretch) == [stretch(0...180)])
}

// MARK: Through the engine

/// The load of a trial on 10 cores: this one from the first second to the last, else calm.
private func load(
    of high: Double, _ seconds: Range<Double>...
) -> @Sendable (Duration) -> Double? {
    { time in seconds.contains { $0.contains(time / .seconds(1)) } ? high : 2 }
}

extension EngineTrial {
    fileprivate func peaks() async throws -> [ClosedRange<Double>] {
        try await engine.peaks(over: .day).map { seconds(of: $0.stretch) }
    }
}

/// The programs that a build starts one after the other, each for this long, `atOnce` at any moment.
private func compilers(
    _ name: String, from start: Double, to end: Double, life: Double, atOnce: Int, cores: Double,
    ids: Int32
) -> [PretendProgram] {
    let step = life / Double(atOnce)
    return stride(from: start, to: end, by: step).enumerated().map { place, birth in
        PretendProgram(
            id: ids + Int32(place), parent: 40, path: "/opt/acme/bin/\(name)", cores: cores,
            life: .seconds(birth) ..< .seconds(birth + life))
    }
}

@Test func aBuildOfShortLivedCompilersIsOnePeakThatNamesThem() async throws {
    let quiet = [
        PretendProgram(
            id: 40, path: "/Applications/Loom Studio.app/Contents/MacOS/Loom Studio", cores: 0.01),
        PretendProgram(id: 41, path: "/usr/libexec/shuttled", cores: 0.02),
    ]
    let build =
        compilers("spooler", from: 600, to: 1_560, life: 3, atOnce: 4, cores: 0.75, ids: 10_000)
        + compilers("weaver", from: 600, to: 1_560, life: 4, atOnce: 8, cores: 1, ids: 20_000)
        + compilers("knotter", from: 1_200, to: 1_560, life: 7, atOnce: 1, cores: 1, ids: 30_000)
    let trial = try await EngineTrial(
        load: load(of: 190, 600..<1_560), processes: { (quiet + build).running(at: $0) })

    await trial.run(for: .seconds(3_600))

    let peaks = try await trial.engine.peaks(over: .day)
    let peak = try #require(peaks.first)
    #expect(peaks.count == 1)
    #expect(trial.seconds(of: peak.stretch) == 600...1_560)
    #expect(peak.load == 190)
    #expect(!peak.goesOn)
    let heaviest = try await trial.engine.processes(in: peak.stretch)
    #expect(heaviest.map(\.name) == ["weaver", "spooler", "knotter", "shuttled", "Loom Studio"])
    #expect(
        heaviest.map(\.app) == [
            "Loom Studio", "Loom Studio", "Loom Studio", "macOS", "Loom Studio",
        ]
    )
    #expect(heaviest.map(\.cores) == heaviest.map(\.cores).sorted(by: >))
}

/// Two rows are above the limit, and the load was so for 90 seconds only.
@Test func aPeakIsAsLongAsTheReadingsSay() async throws {
    let trial = try await EngineTrial(load: load(of: 190, 60..<150, 1_200..<1_330))

    await trial.run(for: .seconds(1_800))

    #expect(try await trial.minutes().count { $0.level == .overloaded } == 6)
    #expect(try await trial.peaks() == [1_200...1_330])
}

/// A row stands for five minutes there, and a peak does not for that.
@Test func onBatteryAPeakIsNotLongerThanTheLoadWasAbove() async throws {
    let trial = try await EngineTrial(
        load: load(of: 190, 300..<340, 1_500..<1_730, 3_000..<4_000), onMains: { _ in false })

    await trial.run(for: .seconds(6_000))

    #expect(try await trial.minutes().count == 20)
    #expect(try await trial.peaks() == [1_500...1_730, 3_000...4_000])
}

@Test func aPeakIsToldWhileItGoesOn() async throws {
    let trial = try await EngineTrial(load: load(of: 190, 600..<1_000))

    await trial.run(for: .seconds(660))
    #expect(try await trial.engine.peaks(over: .day) == [])
    await trial.run(for: .seconds(240))
    #expect(try await trial.peaks() == [600...900])
    #expect(try await trial.engine.peaks(over: .day).map(\.goesOn) == [true])
    await trial.run(for: .seconds(360))
    #expect(try await trial.peaks() == [600...1_000])
    #expect(try await trial.engine.peaks(over: .day).map(\.goesOn) == [true])
    await trial.run(for: .seconds(60))
    #expect(try await trial.engine.peaks(over: .day).map(\.goesOn) == [false])
}

@Test func thePeaksOfASpanAreWholeAlsoWhenTheyBeganBeforeIt() async throws {
    let trial = try await EngineTrial(
        load: load(of: 190, 600..<1_200, 3_000..<4_200, 6_000..<6_600))

    await trial.run(for: .seconds(7_200))

    let start = trial.time.now.date - 7_200
    let inBoth = DateInterval(start: start + 4_000, end: start + 6_060)
    #expect(try await trial.peaks() == [600...1_200, 3_000...4_200, 6_000...6_600])
    #expect(
        try await trial.engine.peaks(over: .hour).map { trial.seconds(of: $0.stretch) }
            == [3_000...4_200, 6_000...6_600])
    #expect(
        try await trial.engine.peaks(in: inBoth).map { trial.seconds(of: $0.stretch) }
            == [3_000...4_200, 6_000...6_600])
    #expect(
        try await trial.engine.peaks(in: DateInterval(start: start + 1_200, end: start + 3_000))
            == [])
}
