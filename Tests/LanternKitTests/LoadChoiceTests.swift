import Foundation
import Testing

@testable import LanternKit

/// Eleven in Greenwich, where the bars of these tests end.
private let end = Date(timeIntervalSince1970: 1_798_714_800)
private let start = end - LoadDay.length

/// The ten minutes of a bar, by its place.
private func ten(_ place: Int) -> DateInterval {
    DateInterval(start: start + Double(place) * 600, duration: 600)
}

/// A stretch from so many seconds after the start of the chart to so many.
private func stretch(_ from: Double, _ to: Double) -> DateInterval {
    DateInterval(start: start + from, end: start + to)
}

private func peak(_ from: Double, _ to: Double, _ load: Double = 150) -> Peak {
    Peak(stretch: stretch(from, to), load: load, cores: 10, goesOn: false)
}

/// Bars with these loads, by their place.
private func day(_ loads: [Int: Double] = [:], peaks: [Peak] = [], later: Double = 0) -> LoadDay {
    let rows = loads.sorted { $0.key < $1.key }.map { place, load in
        Minute(start: ten(place).start, end: ten(place).end, load: load, cores: 10)
    }
    return LoadDay(rows: rows, peaks: peaks, at: end + later, cores: 10)
}

private func bar(_ place: Int) -> LoadChoice { LoadChoice(stretch: ten(place), isPeak: false) }

private func chosen(_ peak: Peak) -> LoadChoice {
    LoadChoice(stretch: peak.stretch, isPeak: true)
}

/// The peak of the frame: it has 9 minutes of bar 9, all of bar 10 and 1 minute of bar 11.
@Test func theBarsOfAPeakAreThoseOfWhichItCoversHalfOrMore() {
    #expect(day().bars(of: chosen(peak(5_460, 6_660))) == 9...10)
    // Half of the second, and one minute of the first.
    #expect(day().bars(of: chosen(peak(6_540, 6_900))) == 11...11)
    // Half of none: the one it covers most, and the first of two that are equal.
    #expect(day().bars(of: chosen(peak(5_800, 6_180))) == 9...9)
    #expect(day().bars(of: chosen(peak(5_820, 6_180))) == 9...9)
}

@Test func theBarOfTenMinutesIsTheOneTheyCoverMost() {
    #expect(day().bars(of: bar(40)) == 40...40)
    #expect(day(later: 60).bars(of: bar(40)) == 40...40)
    #expect(day(later: 360).bars(of: bar(40)) == 39...39)
    #expect(day(later: LoadDay.length).bars(of: bar(40)) == nil)
}

@Test func aClickOnABarOfAPeakGivesTheWholePeakAndElseTheBar() {
    let high = peak(6_060, 6_900, 189)
    let day = day([9: 92, 10: 189, 11: 171], peaks: [high])

    #expect(day.choice(after: .bar(10), from: nil) == chosen(high))
    #expect(day.choice(after: .bar(11), from: nil) == chosen(high))
    #expect(day.choice(after: .bar(9), from: nil) == bar(9))
    #expect(day.choice(after: .bar(12), from: chosen(high)) == bar(12))
}

/// A peak of three minutes may stand high in a bar of which it covers little.
@Test func aClickOnABarAboveTheLimitThatAPeakTouchesGivesThePeak() {
    let short = peak(6_480, 6_660)
    let day = day([10: 135, 11: 140], peaks: [short])

    #expect(day.choice(after: .bar(11), from: nil) == chosen(short))
    #expect(day.choice(after: .bar(10), from: nil) == chosen(short))
}

@Test func theNumberOfAPeakGivesIt() {
    let first = peak(600, 900)
    let day = day([1: 140], peaks: [first])

    #expect(day.choice(after: .peak(first.stretch.start), from: nil) == chosen(first))
    #expect(day.choice(after: .peak(end), from: bar(3)) == bar(3))
}

@Test func leftAndRightGoFromTheFirstOrTheLastBarToTheOneBesideIt() {
    let high = peak(6_000, 7_200)
    let day = day([10: 135, 11: 140], peaks: [high])

    #expect(day.choice(after: .earlierBar, from: chosen(high)) == bar(9))
    #expect(day.choice(after: .laterBar, from: chosen(high)) == bar(12))
    // They give a bar, also inside a peak.
    #expect(day.choice(after: .laterBar, from: bar(9)) == bar(10))
    #expect(day.choice(after: .earlierBar, from: nil) == bar(143))
    #expect(day.choice(after: .laterBar, from: nil) == bar(143))
    // They stay at the ends.
    #expect(day.choice(after: .earlierBar, from: bar(0)) == bar(0))
    #expect(day.choice(after: .laterBar, from: bar(143)) == bar(143))
}

@Test func theButtonsGoToThePeakBeforeAndTheOneAfter() {
    let first = peak(600, 900)
    let second = peak(6_000, 7_200)
    let day = day([1: 12, 10: 12], peaks: [first, second])

    #expect(day.choice(after: .previousPeak, from: chosen(second)) == chosen(first))
    #expect(day.choice(after: .nextPeak, from: chosen(first)) == chosen(second))
    // Counted from the start of the choice, also from a bar inside a peak.
    #expect(day.choice(after: .previousPeak, from: bar(11)) == chosen(second))
    #expect(day.has(.previousPeak, from: chosen(second)))
    #expect(!day.has(.nextPeak, from: chosen(second)))
    #expect(!day.has(.previousPeak, from: chosen(first)))
    #expect(day.choice(after: .nextPeak, from: chosen(second)) == chosen(second))
    #expect(!LoadDay(at: end).has(.nextPeak, from: bar(3)))
}

@Test func clearTakesTheChoiceAway() {
    #expect(day().choice(after: .clear, from: bar(3)) == nil)
}

@Test func theChoiceStaysAtItsTimeAndAPeakThatHasGrownHasItsNewEnd() {
    #expect(day(later: 60).kept(bar(40)) == bar(40))

    let short = peak(6_000, 6_300)
    let grown = peak(6_000, 6_900)
    #expect(day(peaks: [grown], later: 60).kept(chosen(short)) == chosen(grown))
}

@Test func aChoiceThatHasLeftTheChartIsGone() {
    // The chart begins where the bar ends.
    #expect(day(later: 24_600).kept(bar(40)) == nil)
    #expect(day(later: 24_540).kept(bar(40)) == bar(40))
}

/// The clock was set back: the chart ends where the choice begins, or before.
@Test func aChoiceThatLiesAfterTheChartIsGone() {
    #expect(day(later: -600).kept(bar(143)) == nil)
    #expect(day(later: -540).kept(bar(143)) == bar(143))
}

/// A click on a notification asks for a peak by its stretch. Where the day has rows there and no peak, as of a record
/// from before the limit moved, it is ten minutes as any other, unless the load of its bars is overloaded. A day with
/// no row there, as one that could not be read, says nothing of the peak: it stays.
@Test func aPeakThatIsNotThereStaysOneOnlyUnderAnOverloadedLoad() {
    let asked = chosen(peak(5_460, 6_660))

    #expect(day([9: 12, 10: 12, 11: 12]).kept(asked) == bar(10))
    #expect(day().kept(asked) == asked)
    // The load now stands in the last bar also without a row.
    let now = Load(oneMinute: 4, fiveMinutes: 4, fifteenMinutes: 4, cores: 10)
    let atTheEnd = chosen(peak(85_500, LoadDay.length))
    #expect(LoadDay(at: end, now: now, cores: 10).kept(atTheEnd) == atTheEnd)
    #expect(day([9: 12, 10: 140]).kept(asked) == asked)
    #expect(day([9: 130, 10: 130]).kept(asked) == bar(10))
    #expect(day([10: 12], later: LoadDay.length).kept(asked) == nil)
}
