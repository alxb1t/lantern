import Foundation
import LanternPretend
import Testing

@testable import LanternKit

// The rule of the overload on a pretend Mac of 4 cores. Its limit is asked for, so that all here holds whatever
// `Limits` says.

private let limit = LoadLevel.overloadLimit(cores: 4)

private func load(_ oneMinute: Double) -> Load {
    Load(oneMinute: oneMinute, fiveMinutes: 1, fifteenMinutes: 1, cores: 4)
}

@Test func theLimitAsALoadIsThatInTimesTheCores() {
    #expect(limit == Limits.overloadedLoad * 4)
    // So on the 4 cores of this Mac all stands at 52 (plan 10, *Done when*).
    #expect(limit == 52)
    #expect(LoadLevel.overloadLimit(cores: 10) == 130)
}

@Test func aLoadIsOverloadedAboveTheLimitAndNotAtIt() {
    #expect(!load(limit).level.isOverloaded)
    #expect(load(limit).level.status == .ok)
    #expect(load(limit + 0.1).level.isOverloaded)
    #expect(load(limit + 0.1).level.status == .watch)
}

private let end = Date(timeIntervalSince1970: 1_798_714_800)

/// A peak that only touches a bar is chosen by a click on it when the bar is overloaded.
@Test func aClickOnABarThatIsOverloadedChoosesThePeakThatItTouches() {
    // Ten seconds of the peak in the bar at the place 141.
    let touching = Peak(
        stretch: DateInterval(start: end - 2_400, end: end - 1_790), load: limit + 1, cores: 4,
        goesOn: false)
    func clicked(_ load: Double) -> Bool? {
        let rows = [Minute(start: end - 1_800, end: end - 1_200, load: load, cores: 4)]
        let day = LoadDay(rows: rows, peaks: [touching], at: end, cores: 4)
        return day.choice(after: .bar(141), from: nil)?.isPeak
    }

    #expect(clicked(limit + 1) == true)
    #expect(clicked(limit) == false)
}

/// The peaks of rows go by the same limit.
@Test func thePeaksOfRowsAreThoseAboveTheLimit() {
    func peaks(_ load: Double) -> [Double] {
        let rows = (0..<3).map {
            Minute(
                start: end + Double($0) * 60, end: end + Double($0 + 1) * 60, load: load, cores: 4)
        }
        return Peak.peaks(in: rows, seenAt: end + 1_000).map(\.load)
    }

    #expect(peaks(limit + 1) == [limit + 1])
    #expect(peaks(limit) == [])
}
