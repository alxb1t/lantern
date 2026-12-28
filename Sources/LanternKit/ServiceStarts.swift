import Foundation

/// *Starts* in plain words, by fixed cases (plan 04, D7).
extension ServiceDefinition {
    private static let asItSays = "as its definition says"

    public func startsInWords(_ clock: ClockStyle, _ domain: ServiceDomain) -> String {
        var cases: [String] = []
        if !times.isEmpty {
            guard let words = timesInWords(clock) else { return Self.asItSays }
            cases.append(words)
        }
        if let interval {
            guard interval > 0 else { return Self.asItSays }
            cases.append(Self.every(interval))
        }
        if runsAtLoad { cases.append(domain == .system ? "when the Mac starts" : "at login") }
        if watchesFiles { cases.append("when a file changes") }
        if isKeptRunning { cases.append("kept running") }
        if cases.isEmpty { return hasOtherStart ? Self.asItSays : "on demand" }
        return Self.joined(cases, isAlwaysWithComma: true)
    }

    /// `a and b`, `a, b, and c`; the cases of a start always with a comma: `at login, and kept running`.
    private static func joined(_ words: [String], isAlwaysWithComma: Bool = false) -> String {
        guard let last = words.last, words.count > 1 else { return words.first ?? "" }
        let comma = isAlwaysWithComma || words.count > 2 ? "," : ""
        return words.dropLast().joined(separator: ", ") + "\(comma) and \(last)"
    }

    private static func every(_ seconds: Int) -> String {
        let units = [(86_400, "day"), (3_600, "hour"), (60, "minute"), (1, "second")]
        let (length, unit) = units.first { seconds.isMultiple(of: $0.0) } ?? (1, "second")
        let count = seconds / length
        return count == 1 ? "every \(unit)" : "every \(count) \(unit)s"
    }

    private func timesInWords(_ clock: ClockStyle) -> String? {
        guard times.allSatisfy({ $0.month == nil && $0.minute != nil }) else { return nil }
        if times.allSatisfy({ $0.hour == nil && $0.day == nil && $0.weekday == nil }) {
            return Self.everyHour(Set(times.compactMap(\.minute)).sorted())
        }
        guard times.allSatisfy({ $0.hour != nil }) else { return nil }
        let ofDay = Set(times.map { ($0.hour ?? 0) * 60 + ($0.minute ?? 0) }).sorted()
        let weekdays = Set(times.compactMap(\.weekday))
        let days = Set(times.compactMap(\.day))
        // Days of the week or of the month, not both; and each of them at each of the times.
        guard weekdays.isEmpty || days.isEmpty,
            times.allSatisfy({ ($0.weekday == nil) == weekdays.isEmpty }),
            times.allSatisfy({ ($0.day == nil) == days.isEmpty }),
            Set(times).count == ofDay.count * max(1, weekdays.count + days.count)
        else { return nil }
        let at = "at " + Self.joined(ofDay.map { clock.words(minuteOfDay: $0) })
        if !days.isEmpty {
            return "on the \(Self.joined(days.sorted().map(Self.ordinal))) of each month \(at)"
        }
        if !weekdays.isEmpty, weekdays.count < 7 {
            let names = [
                "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday",
            ]
            return "every \(Self.joined(weekdays.sorted().map { names[$0 - 1] })) \(at)"
        }
        // By night, from midnight to six.
        return "every \(ofDay.allSatisfy { $0 < 6 * 60 } ? "night" : "day") \(at)"
    }

    private static func everyHour(_ minutes: [Int]) -> String {
        if minutes == [0] { return "every hour" }
        let word = minutes.count == 1 ? "minute" : "minutes"
        return "every hour at \(word) \(joined(minutes.map { "\($0)" }))"
    }

    private static func ordinal(_ day: Int) -> String {
        let ending =
            switch (day % 10, day / 10) {
            case (_, 1): "th"
            case (1, _): "st"
            case (2, _): "nd"
            case (3, _): "rd"
            default: "th"
            }
        return "\(day)\(ending)"
    }
}

extension ClockStyle {
    /// A time of day, by the minutes since midnight.
    fileprivate func words(minuteOfDay: Int) -> String {
        let parts = DateComponents(
            year: 2001, month: 1, day: 1, hour: minuteOfDay / 60, minute: minuteOfDay % 60)
        return calendar.date(from: parts).map { words(for: $0) } ?? ""
    }
}
