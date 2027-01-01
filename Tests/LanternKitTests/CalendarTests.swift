import Foundation
import Testing

@testable import LanternKit

@Test(arguments: [(20_260_329, 23), (20_261_025, 25)])
func aDayAndTheClockAgreeWhereTheClocksChange(number: Int, hours: Int) throws {
    let zone = try #require(TimeZone(identifier: "Europe/Berlin"))
    let clock = ClockStyle(has24Hours: true, timeZone: zone)
    let day = Day(number: number)
    let start = day.start(in: zone)
    let next = day.adding(days: 1).start(in: zone)

    #expect(next.timeIntervalSince(start) == Double(hours) * 3_600)
    #expect(Day(next - 1, in: zone) == day)
    #expect(Day(next, in: zone) == day.adding(days: 1))
    #expect(clock.isSameDay(start, next - 1))
    #expect(!clock.isSameDay(start, next))
    #expect(clock.days(from: start, to: next - 1) == 0)
    #expect(clock.days(from: next - 1, to: next) == 1)
    #expect(clock.words(for: start) == "00:00")
    #expect(clock.words(for: next - 60) == "23:59")
}
