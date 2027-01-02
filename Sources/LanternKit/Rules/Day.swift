import Foundation

/// A day of the calendar, whatever the hour.
public struct Day: Hashable, Comparable, Sendable {
    /// The day in digits: 20261231 is the last of 2026.
    public let number: Int

    public init(number: Int) {
        self.number = number
    }

    /// The day on which this is, in this part of the world.
    public init(_ date: Date, in timeZone: TimeZone = .current) {
        let parts = Calendar.gregorian(in: timeZone).dateComponents(
            [.year, .month, .day], from: date)
        number = (parts.year ?? 0) * 10_000 + (parts.month ?? 0) * 100 + (parts.day ?? 0)
    }

    /// When the day begins there.
    public func start(in timeZone: TimeZone = .current) -> Date {
        let parts = DateComponents(
            year: number / 10_000, month: number / 100 % 100, day: number % 100)
        return Calendar.gregorian(in: timeZone).date(from: parts) ?? .distantPast
    }

    /// So many days later, or earlier below zero.
    public func adding(days: Int) -> Day {
        // In Greenwich each day has 24 hours.
        Day(start(in: .gmt) + Double(days) * 86_400, in: .gmt)
    }

    /// How many days of the calendar lie from this one to the other: below zero when the other is earlier.
    func days(to other: Day) -> Int {
        // In Greenwich each day has 24 hours.
        Int((other.start(in: .gmt).timeIntervalSince(start(in: .gmt)) / 86_400).rounded())
    }

    public static func < (one: Day, other: Day) -> Bool { one.number < other.number }
}

extension Calendar {
    /// The Gregorian calendar of this time zone, by which the days and the times of day go.
    static func gregorian(in timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }
}
