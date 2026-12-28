import Foundation

/// How a time of day is written: `14:32`, or `2:32 PM`.
public struct ClockStyle: Equatable, Sendable {
    public let has24Hours: Bool
    public let timeZone: TimeZone

    public init(has24Hours: Bool, timeZone: TimeZone) {
        self.has24Hours = has24Hours
        self.timeZone = timeZone
    }

    /// As the user has set it for macOS.
    public static var system: ClockStyle {
        let cycle = Locale.autoupdatingCurrent.hourCycle
        return ClockStyle(
            has24Hours: cycle == .zeroToTwentyThree || cycle == .oneToTwentyFour,
            timeZone: .autoupdatingCurrent)
    }

    /// A full hour on the axis of a chart: `15:00`, or `3 PM`.
    func hourWords(for date: Date) -> String {
        let words = words(for: date)
        return has24Hours ? words : words.replacing(":00", with: "")
    }

    /// The calendar of this clock's time zone.
    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    func words(for date: Date, withSeconds: Bool = false) -> String {
        let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
        let hour = parts.hour ?? 0
        let rest = [parts.minute, withSeconds ? parts.second : nil].compactMap(\.self)
            .map { ":" + $0.inTwoDigits }.joined()
        return has24Hours
            ? hour.inTwoDigits + rest
            : "\(hour % 12 == 0 ? 12 : hour % 12)\(rest) \(hour < 12 ? "AM" : "PM")"
    }
}

extension Int {
    fileprivate var inTwoDigits: String { self < 10 ? "0\(self)" : "\(self)" }
}
