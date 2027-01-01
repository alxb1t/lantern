import Foundation

/// What the engine knows of the health: the last readings, and those of each day.
public struct HealthHistory: Equatable, Sendable {
    public var health: Health
    /// Whether the Mac was asked by now. Before that, what is not there may still come.
    public var isAsked: Bool
    /// The days of the last 12 months of which something is known, the oldest first, today among them.
    public var days: [HealthDay]
    /// The first day of the record. Crash reports go back further.
    public var began: Day?

    public init(
        health: Health = Health(), isAsked: Bool = false, days: [HealthDay] = [], began: Day? = nil
    ) {
        self.health = health
        self.isAsked = isAsked
        self.days = days
        self.began = began
    }
}

/// All that the Health view says, and none of how it looks: `docs/design/SPEC.md`, section 5.4, with the changes of plan
/// 06.
public struct HealthContent: Equatable, Sendable {
    /// The line above the rows. It goes away after 7 days.
    public let firstDays: String?
    /// The five values, from the top to the bottom.
    public let rows: [HealthRow]

    public init(firstDays: String?, rows: [HealthRow]) {
        self.firstDays = firstDays
        self.rows = rows
    }

    /// What each value says stands in its own file, such as `HealthBattery.swift`.
    public init(_ history: HealthHistory, now: Date, clock: ClockStyle) {
        self.init(
            firstDays: Self.firstDays(since: history.began, now: now, clock: clock),
            rows: HealthValue.inView.map {
                HealthRow($0, in: history, now: now, clock: clock)
            })
    }

    /// The line of the first 7 days of the record (plan 06, D9). After the first of them it names the day.
    private static func firstDays(since began: Day?, now: Date, clock: ClockStyle) -> String? {
        guard let began else { return nil }
        let start = began.start(in: clock.timeZone)
        let reports = "Crash reports go back \(Crashes.days) days."
        return switch clock.days(from: start, to: now) {
        case 0: "Trends start today, with one reading each. \(reports)"
        case 1..<7: "Trends started \(clock.dayWords(for: start)). \(reports)"
        default: nil
        }
    }
}

/// One value of the health, on its own panel.
public struct HealthRow: Equatable, Sendable {
    /// The large word or number.
    public enum Figure: Equatable, Sendable {
        case value(String)
        /// `not available`, or `reading` before the Mac was asked: regular, and soft.
        case missing(String)

        public var text: String {
            switch self {
            case .value(let text), .missing(let text): text
            }
        }
    }

    public let value: HealthValue
    /// Such as `Battery`.
    public let name: String
    /// Nothing for the crashes, and for what is not known.
    public let status: Status?
    public let figure: Figure
    /// After the figure: `of design capacity`.
    public let unit: String?
    /// The line of plain words under it.
    public let line: String?
    public let trend: HealthTrend?

    public init(
        value: HealthValue, name: String, status: Status?, figure: Figure, unit: String?,
        line: String?, trend: HealthTrend?
    ) {
        self.value = value
        self.name = name
        self.status = status
        self.figure = figure
        self.unit = unit
        self.line = line
        self.trend = trend
    }
}
