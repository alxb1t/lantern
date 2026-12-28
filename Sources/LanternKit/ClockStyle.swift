import Foundation

/// How a time of day is written, `14:32` or `2:32 PM`, and a day of this clock's time zone.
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

    func isSameDay(_ one: Date, _ other: Date) -> Bool {
        calendar.isDate(one, inSameDayAs: other)
    }

    /// A day, such as `15 Aug`.
    func dayWords(for date: Date) -> String {
        "\(calendar.component(.day, from: date)) \(monthWords(for: date))"
    }

    /// The month of a day, such as `Aug`.
    func monthWords(for date: Date) -> String {
        let months = [
            "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
        ]
        return months[calendar.component(.month, from: date) - 1]
    }

    /// A day, with its year when that is another than the year of `now`: `21 Nov 2025`.
    func dayWords(for date: Date, seenFrom now: Date) -> String {
        let year = calendar.component(.year, from: date)
        let words = dayWords(for: date)
        return year == calendar.component(.year, from: now) ? words : "\(words) \(year)"
    }

    /// How many days of the calendar lie between the two, and none for one that lies ahead.
    func days(from date: Date, to now: Date) -> Int {
        let start = calendar.startOfDay(for: date)
        let end = calendar.startOfDay(for: now)
        return max(0, calendar.dateComponents([.day], from: start, to: end).day ?? 0)
    }

    /// What is unused or untouched for this long or longer is old.
    static let oldDays = 90

    /// Such as `today`, `3 days ago` or `5 months ago`: a month is 30 days here, and a year 365.
    static func age(days: Int) -> String {
        switch days {
        case 0: "today"
        case 1: "yesterday"
        case ..<14: "\(days) days ago"
        case ..<60: "\(days / 7) weeks ago"
        case ..<730: "\(days / 30) months ago"
        default: "\(days / 365) years ago"
        }
    }

    /// A moment of a scan, seen from now: `09:12` of today, `yesterday 09:12`, `21 Dec 09:12`.
    func momentWords(for date: Date, seenFrom now: Date) -> String {
        switch days(from: date, to: now) {
        case 0: words(for: date)
        case 1: "yesterday \(words(for: date))"
        default: "\(dayWords(for: date, seenFrom: now)) \(words(for: date))"
        }
    }

    /// The same, with `today` for one of today: `today 09:12`.
    func scanWords(for date: Date, seenFrom now: Date) -> String {
        (days(from: date, to: now) == 0 ? "today " : "") + momentWords(for: date, seenFrom: now)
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
