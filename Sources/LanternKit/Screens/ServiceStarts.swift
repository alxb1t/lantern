import Foundation

/// *Starts* in plain words, by fixed cases (plan 04, D7): when it is started, and then when launchd starts it again.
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
        cases += events.sorted { $0.rawValue < $1.rawValue }.map(\.words)
        if startsOnMount { cases.append("when a disk is mounted") }
        guard let kept = keptInWords else { return Self.asItSays }
        cases += kept
        if cases.isEmpty { return hasOtherStart ? Self.asItSays : "on demand" }
        return Self.joined(cases, isAlwaysWithComma: true)
    }

    /// The rules of `KeepAlive`: first after which end it is started again, then while what it is kept running.
    /// Nothing when one of them has no words.
    private var keptInWords: [String]? {
        guard !keepAlive.contains(.other) else { return nil }
        var cases: [String] = []
        if keepAlive.contains(.always) { cases.append("kept running") }
        var ends: [String] = []
        for isAfterCrash in [true, false] where keepAlive.contains(.crash(isAfterCrash)) {
            ends.append(isAfterCrash ? "crashes" : "ends without a crash")
        }
        for isSuccessful in [false, true]
        where keepAlive.contains(.exit(isSuccessful: isSuccessful)) {
            ends.append(isSuccessful ? "exits without an error" : "exits with an error")
        }
        if keepAlive.contains(.crash(false)), ends.count == 1 {
            cases.append("restarted unless it crashes")
        } else if !ends.isEmpty {
            cases.append("restarted if it \(ends.joined(separator: " or "))")
        }
        let whiles: [(KeepAlive, String)] = [
            (.files(areThere: true), "a file is there"),
            (.files(areThere: false), "a file is not there"),
            (.otherServices(areOn: true), "another service is on"),
            (.otherServices(areOn: false), "another service is off"),
            (.network(isUp: true), "the network is up"),
            (.network(isUp: false), "the network is down"),
        ]
        cases += whiles.filter { keepAlive.contains($0.0) }.map { "kept running while \($0.1)" }
        return cases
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

extension ServiceDefinition.Event {
    fileprivate var words: String {
        switch self {
        case .hardware: "when matching hardware appears"
        case .notification: "on a notification of the system"
        case .schedule: "when macOS schedules it"
        case .other: "on an event of the system"
        }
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
