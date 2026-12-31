import Foundation
import Testing

@testable import LanternKit

private let limit = LoadLevel.overloadLimit(cores: 4)

@Test func theLimitStandsOnAScaleToTwiceTheCores() {
    let scale = LoadScale(cores: 4, loads: [1, nil, 8])

    #expect(scale.limit == limit)
    #expect(scale.top == 8)
    #expect(scale.lineWords == "4 cores")
}

@Test func theScaleGrowsToTheHighestBar() {
    #expect(LoadScale(cores: 4, loads: [30, 9]).top == 30)
    #expect(LoadScale(cores: 4, loads: []).top == 8)
}

/// Nothing is known of the Mac: there is no line, and the scale is that of the frames' Mac.
@Test func withoutCoresThereIsNoLine() {
    let scale = LoadScale(cores: nil, loads: [])

    #expect(scale.lineWords == nil)
    #expect(scale.top == 20)
}

@Test func theBarsOfTheHourAndTheChartOfTheDayHaveTheScaleOfTheirLoads() {
    let day = LoadDay(at: Date(timeIntervalSince1970: 1_798_714_800), cores: 4)

    #expect(LoadBars(loads: [1, 30], cores: 4).scale == LoadScale(cores: 4, loads: [30]))
    #expect(DayChart(day, clock: .system).scale == LoadScale(cores: 4, loads: []))
}
