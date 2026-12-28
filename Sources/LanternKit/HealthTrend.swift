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

    /// Phase 2 makes the trend of a value here. Nothing for one that has none, and before its first reading.
    public init?(of value: HealthValue, in history: HealthHistory, now: Date, clock: ClockStyle) {
        return nil
    }
}
