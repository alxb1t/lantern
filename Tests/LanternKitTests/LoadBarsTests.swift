import Foundation
import LanternPretend
import Testing

@testable import LanternKit

/// The clock on the wall at a full hour, from which the seconds below count.
private let hour = Date(timeIntervalSince1970: 1_798_714_800)

private func now(_ second: Double, load: Double) -> Now {
    Now(
        date: hour + second,
        load: Load(oneMinute: load, fiveMinutes: 1, fifteenMinutes: 1, cores: 10),
        levelSince: hour, isOnMains: true)
}

private func row(_ seconds: ClosedRange<Double>, _ load: Double) -> Minute {
    Minute(start: hour + seconds.lowerBound, end: hour + seconds.upperBound, load: load, cores: 10)
}

private func bars(_ rows: [Minute], and now: Now) -> [Double?] {
    LoadBars(rows, and: now, count: 4, each: .seconds(120)).loads
}

@Test func aBarHasTheHighestLoadOfItsTime() {
    let rows = [row(0...60, 3), row(60...120, 5), row(120...180, 2), row(180...240, 1)]

    #expect(bars(rows, and: now(250, load: 4)) == [nil, 5, 2, 4])
    #expect(bars(rows + [row(240...300, 6)], and: now(300, load: 4)) == [nil, 5, 2, 6])
}

@Test func aTimeWithoutARowIsAGap() {
    let rows = [row(0...60, 3), row(300...360, 2)]
    #expect(bars(rows, and: now(370, load: 1)) == [3, nil, 2, 1])
}

@Test func aRowOfFiveMinutesFillsItsBars() {
    #expect(bars([row(30...330, 3)], and: now(370, load: 1)) == [3, 3, 3, 1])
}

/// The first row after a start is like this when the Mac falls asleep before a row is due: its two ends are the same whole
/// second. On a full two minutes it lies in the bar that begins there.
@Test func aRowOfNoLengthOnAFullStepIsInTheBarThatBeginsThere() {
    let now = now(370, load: 1)
    #expect(bars([row(120...120, 3)], and: now) == [nil, 3, nil, 1])
    #expect(bars([row(0...0, 3)], and: now) == [3, nil, nil, 1])
    #expect(bars([row(-120 ... -120, 3)], and: now) == [nil, nil, nil, 1])
}

/// A bar moves to the left as a whole: between two of its steps nothing changes but the last one.
@Test func aRowStaysInItsBar() {
    let rows = [row(10...70, 3), row(70...130, 5), row(130...190, 2)]
    let seen = Set([240.0, 270, 300, 359].map { bars(rows, and: now($0, load: 1)) })
    #expect(seen == [[nil, 5, 5, 1]])
    #expect(bars(rows, and: now(360, load: 1)) == [5, 5, nil, 1])
}

@Test func whatIsOlderThanTheChartIsLeftOut() {
    #expect(bars([row(0...60, 9), row(100...130, 7)], and: now(480, load: 1)) == [7, nil, nil, 1])
    #expect(bars([row(-900...600, 7)], and: now(480, load: 1)) == [7, 7, 7, 7])
}

@Test func theHourHasThirtyBarsOfTwoMinutes() throws {
    let overview = PopoverScene.warnings.overview
    let chart = LoadBars.lastHour(
        try #require(overview.lastHour), and: try #require(overview.now))

    #expect(chart.loads.count == 30)
    #expect(chart.loads.first == 4.75)
    #expect(chart.loads.last == 18.9)
    #expect(chart.scale.limit == 10)
}
