import Foundation

/// The last 12 months of one value of the health, one mark a week, growing in from the right: `docs/design/SPEC.md`,
/// sections 5.4 and 10. Where the marks stand is the drawing's.
public struct HealthTrend: Equatable, Sendable {
    /// The weeks of the whole time scale. The last is that of the seven days that end today.
    public static let weeks = 52

    /// The oldest first, and the last is now. There are none for the time before the first reading.
    public enum Marks: Equatable, Sendable {
        /// The battery, in percent.
        case line([Point], limit: Double)
        /// The self-test of the SSD: whether every reading of the week was well. Without a reading there is no tick.
        case ticks([Bool])
        /// The hours above normal in each week. Nothing for a week without a reading.
        case hours([Double?])
        /// The crash reports of each week.
        case reports([Int])

        /// How many there are: 52 in a year.
        public var count: Int {
            switch self {
            case .line(let points, _): points.count
            case .ticks(let ticks): ticks.count
            case .hours(let hours): hours.count
            case .reports(let reports): reports.count
            }
        }
    }

    public struct Point: Equatable, Sendable {
        /// How far back it lies, in the unit of the trend's age: in days in the first weeks, else in weeks.
        public let ago: Int
        public let value: Double

        public init(ago: Int, value: Double) {
            self.ago = ago
            self.value = value
        }
    }

    /// How much there is of it, and with that what stands at the beginning of the axis.
    public enum Age: Equatable, Sendable {
        /// One day: no beginning is named.
        case firstDay
        /// Less than 8 weeks. The line has a point for each day, and its first day, `20 Dec`, stands under its start.
        case firstWeeks(days: Int, first: String)
        /// From 8 weeks on: the month at the left end of the scale, `Dec 2025`.
        case months(left: String)
    }

    public let marks: Marks
    public let age: Age
    /// What the marks mean, such as `hours above normal`.
    public let meaning: String
    /// What VoiceOver says of it, as one sentence.
    public let label: String

    public init(marks: Marks, age: Age, meaning: String, label: String) {
        self.marks = marks
        self.age = age
        self.meaning = meaning
        self.label = label
    }

    /// The days of the first 8 weeks: in them the line has a point for each day.
    private static let firstWeeksDays = 8 * 7

    /// The trend of a value from the days of the record. Nothing for one that has none, and before its first reading.
    public init?(of value: HealthValue, in history: HealthHistory, now: Date, clock: ClockStyle) {
        let today = Day(now, in: clock.timeZone)
        // Somebody may have set the clock back: what lies ahead is left out, as is what is older than the scale.
        let days = history.days.map { (ago: $0.day.days(to: today), day: $0) }
            .filter { (0..<Self.weeks * 7).contains($0.ago) }
        switch value {
        case .battery:
            let read = Self.read(days) { $0.health.battery?.value.capacityPercent }
            guard let first = read.map(\.ago).max() else { return nil }
            let age = Self.age(first: first, today: today, clock: clock)
            let points: [Point]
            if case .months = age {
                points = Self.byWeek(read).enumerated().reversed().compactMap { week, values in
                    // The oldest day is the first, so the last value of the week is the one that stays.
                    values.last.map { Point(ago: week, value: Double($0)) }
                }
            } else {
                points = read.map { Point(ago: $0.ago, value: Double($0.value)) }
            }
            let ends = [points.first, points.last].compactMap(\.self).map { "\(Int($0.value))%" }
            self.init(
                marks: .line(points, limit: Double(Limits.batteryTrendLine)), age: age,
                meaning: "line at \(Limits.batteryTrendLine)%", of: value, since: first,
                now: now, clock: clock,
                saying: points.count > 1 ? "from \(ends[0]) to \(ends[1])" : ends[0])
        case .drive:
            // Whether each self-test that was read is well.
            let read = Self.read(days) { day in
                day.health.drive.flatMap { $0.value.selfTest == nil ? nil : !$0.value.hasFailed }
            }
            guard let first = read.map(\.ago).max() else { return nil }
            let weeks = Self.byWeek(read).reversed()
            let ticks = weeks.map { !$0.isEmpty && !$0.contains(false) }
            let readWeeks = weeks.count { !$0.isEmpty }
            let passed = ticks.count { $0 }
            let saying =
                readWeeks > 1
                ? "self-test verified in \(passed) of \(readWeeks) weeks"
                : "self-test \(passed == 0 ? "not " : "")verified"
            self.init(
                marks: .ticks(ticks), age: Self.age(first: first, today: today, clock: clock),
                meaning: "self-test, weekly", of: value, since: first, now: now, clock: clock,
                saying: saying)
        case .heat:
            self.init(
                hoursOf: value, days, today: today, now: now, clock: clock,
                read: { $0.health.heat?.value.secondsAboveNominal })
        case .memory:
            self.init(
                hoursOf: value, days, today: today, now: now, clock: clock,
                read: { $0.health.memory?.value.secondsAboveNormal })
        case .crashes:
            let read = Self.read(days) { $0.crashReports }
            guard let first = read.map(\.ago).max() else { return nil }
            let reports = Self.byWeek(read).reversed().map { $0.reduce(0, +) }
            let sum = reports.reduce(0, +)
            self.init(
                marks: .reports(reports),
                age: Self.age(first: first, today: today, clock: clock), meaning: "per week",
                of: value, since: first, now: now, clock: clock,
                saying: sum == 0 ? "no reports" : sum == 1 ? "1 report" : "\(sum) reports")
        case .disk:
            return nil
        }
    }

    /// The hours above normal in each week, for a value of which the record counts them. `read` gives the seconds of
    /// one day.
    private init?(
        hoursOf value: HealthValue, _ days: [(ago: Int, day: HealthDay)], today: Day, now: Date,
        clock: ClockStyle, read seconds: (HealthDay) -> Double?
    ) {
        let read = Self.read(days, seconds)
        guard let first = read.map(\.ago).max() else { return nil }
        let hours = Self.byWeek(read).reversed().map {
            $0.isEmpty ? nil : $0.reduce(0, +) / 3_600
        }
        self.init(
            marks: .hours(hours), age: Self.age(first: first, today: today, clock: clock),
            meaning: "hours above normal", of: value, since: first, now: now, clock: clock,
            saying: Self.words(hours: hours.compactMap(\.self).reduce(0, +)))
    }

    /// With the sentence for VoiceOver, such as `Crashes, since 26 Nov: 8 reports.` `since` says how many days back
    /// the first reading lies. The 12 months are named only when it stands in the oldest week of the scale.
    private init(
        marks: Marks, age: Age, meaning: String, of value: HealthValue, since ago: Int, now: Date,
        clock: ClockStyle, saying: String
    ) {
        let span: String
        if ago == 0 {
            span = "today"
        } else if ago / 7 == Self.weeks - 1 {
            span = "last 12 months"
        } else {
            let first = Day(now, in: clock.timeZone).adding(days: -ago).start(in: clock.timeZone)
            span = "since \(clock.dayWords(for: first, seenFrom: now))"
        }
        self.init(
            marks: marks, age: age, meaning: meaning, label: "\(value.name), \(span): \(saying).")
    }

    /// The days that have a value, the oldest first, each with how many days back it lies.
    private static func read<Value>(
        _ days: [(ago: Int, day: HealthDay)], _ value: (HealthDay) -> Value?
    ) -> [(ago: Int, value: Value)] {
        days.compactMap { day in value(day.day).map { (day.ago, $0) } }
    }

    /// The values of each week, from that of today back to that of the first reading. A week is seven days, and the
    /// last of them ends today.
    private static func byWeek<Value>(_ read: [(ago: Int, value: Value)]) -> [[Value]] {
        var weeks = [[Value]](repeating: [], count: (read.map(\.ago).max() ?? 0) / 7 + 1)
        for one in read { weeks[one.ago / 7].append(one.value) }
        return weeks
    }

    /// By the first day that has the value.
    private static func age(first ago: Int, today: Day, clock: ClockStyle) -> Age {
        if ago == 0 { return .firstDay }
        if ago + 1 < firstWeeksDays {
            let start = today.adding(days: -ago).start(in: clock.timeZone)
            return .firstWeeks(days: ago + 1, first: clock.dayWords(for: start))
        }
        // The first of this month, a year ago.
        let start = Day(number: (today.number / 100 - 100) * 100 + 1).start(in: clock.timeZone)
        return .months(left: "\(clock.monthWords(for: start)) \(today.number / 10_000 - 1)")
    }

    private static func words(hours: Double) -> String {
        if hours == 0 { return "no hours above normal" }
        if hours < 1 { return "less than 1 hour above normal" }
        let whole = Int(hours.rounded())
        return "\(whole) \(whole == 1 ? "hour" : "hours") above normal"
    }
}
