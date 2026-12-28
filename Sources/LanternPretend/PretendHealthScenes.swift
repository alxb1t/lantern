import Foundation
import LanternKit

/// The states of the Health view that the design has a frame of, each with the figures of its frame, as near as the
/// changes of plan 06 allow: the memory is told by its pressure, and the crashes have no state.
public enum HealthScene: String, CaseIterable, Sendable {
    case now
    case firstDay = "first-day"
    case allIsWell = "all-is-well"
    case warnAndNotAvailable = "warn-and-not-available"

    /// That of the file, without the appearance.
    public var frame: String { "health-\(rawValue)" }

    /// The state of the frame of the window round the view.
    public var overview: Overview {
        var overview =
            switch self {
            case .now, .warnAndNotAvailable: PopoverScene.normal.overview
            case .firstDay: PopoverScene.firstDay.overview
            case .allIsWell: PopoverScene.allIsWell.overview
            }
        overview.health = .read(history.health)
        return overview
    }

    public var content: HealthContent {
        HealthContent(history, now: Self.date, clock: PopoverScene.clock)
    }

    /// What no frame shows, for the smallest window: the longest words that each row has.
    public static var crowded: HealthContent {
        var history = HealthScene.firstDay.history
        history.health = Health(
            battery: dated(
                Battery(
                    cycles: 1251, capacityPercent: 78, condition: "Service Recommended",
                    designCycles: 1000)),
            drive: dated(
                Drive(
                    selfTest: nil,
                    log: DriveLog(criticalWarning: 0, percentageUsed: 104, bytesWritten: 0))),
            heat: dated(Heat(state: .critical, degrees: 105, secondsAboveNominal: 0)),
            memory: dated(
                MemoryUse(
                    pressure: .critical,
                    memory: Memory(bytes: 16 << 30, swapBytes: 1 << 30, swapUsedBytes: 512 << 20),
                    secondsAboveNormal: 0)),
            crashes: dated(
                CrashCount(
                    count: 1044,
                    newest: CrashReport(
                        process: "com.acme.loom-shuttle-testing-helper", date: newestCrash,
                        origin: .user))))
        return HealthContent(history, now: date, clock: PopoverScene.clock)
    }

    public static let date = PopoverScene.date((14, 32, 0))

    private static let newestCrash = date - 3 * 86_400

    private static func dated<Value>(_ value: Value, on date: Date = date) -> Dated<Value> {
        Dated(value, date: date)
    }

    /// The readings of a pretend year, or of its first day.
    public var history: HealthHistory {
        let today = Day(Self.date, in: PopoverScene.clock.timeZone)
        // On the first day the record knows of the days before only their crash reports, which go back 30 days.
        let ago = self == .firstDay ? Crashes.days : HealthTrend.weeks * 7 - 1
        let days = (0...ago).reversed().map { ago in
            let isKnown = ago == 0 || self != .firstDay
            // The week of the day, the last of which is the seven days that end today, and its place in that week.
            let week = HealthTrend.weeks - 1 - ago / 7
            let place = 6 - ago % 7
            return HealthDay(
                day: today.adding(days: -ago),
                health: isKnown ? health(week: week, place: place, ago: ago) : Health(),
                crashReports: reports(week: week, ago: ago))
        }
        return HealthHistory(
            health: days.last?.health ?? Health(), isAsked: true, days: days,
            began: self == .firstDay ? today : days.first?.day)
    }

    /// The health of a day. The last day of each week carries the hours of that week.
    private func health(week: Int, place: Int, ago: Int) -> Health {
        let date = Self.date - Double(ago) * 86_400
        // On the first day nothing has been counted yet.
        let isLast = place == 6 && self != .firstDay
        let drive = Drive(selfTest: "Verified", log: nil)
        let heat = Heat(
            state: .nominal, degrees: nil,
            secondsAboveNominal: isLast ? (Self.hoursOfHeat[week] ?? 0) * 3_600 : 0)
        let isWell = self == .allIsWell
        let pressure: MemoryPressure = isWell ? .normal : .warning
        let memory = MemoryUse(
            pressure: pressure,
            memory: Memory(
                bytes: 16 << 30, swapBytes: (isWell ? 2 : 8) << 30,
                swapUsedBytes: Int((isWell ? 1.2 : 6.8) * Double(1 << 30))),
            secondsAboveNormal: isLast ? hoursOfPressure(week: week) * 3_600 : 0)
        return Health(
            battery: Self.dated(battery(week: week), on: date),
            drive: self == .warnAndNotAvailable ? nil : Self.dated(drive, on: date),
            heat: Self.dated(heat, on: date), memory: Self.dated(memory, on: date),
            crashes: ago == 0 ? Self.dated(Self.crashes, on: date) : nil)
    }

    /// The capacity of each week is that of the point of the frame's line, in whole percent.
    private func battery(week: Int) -> Battery {
        let percent: Int
        let cycles: Int
        var condition = "Normal"
        switch self {
        case .now:
            (percent, cycles) = (Self.percent(of: Self.batteryNow[week]), 244)
        case .firstDay:
            (percent, cycles) = (80, 244)
        case .allIsWell:
            // Its line begins higher, and falls less far.
            percent = Int((91 + (14.92 - Self.batteryWell[week]) / 1.416).rounded())
            cycles = 96
        case .warnAndNotAvailable:
            // The line of `now`, two percent lower.
            (percent, cycles) = (Self.percent(of: Self.batteryNow[week]) - 2, 251)
            if week == HealthTrend.weeks - 1 { condition = "Service Recommended" }
        }
        return Battery(
            cycles: cycles, capacityPercent: percent, condition: condition, designCycles: 1000)
    }

    /// In the frame 80% stands at 25.5, and a percent is 2.1875 points.
    private static func percent(of y: Double) -> Int {
        Int((80 + (25.5 - y) / 2.1875).rounded())
    }

    /// The heights of the points of the frames' lines, one for each week.
    private static let batteryNow = [
        7.25, 7.72, 8.64, 9.07, 9.31, 9.38, 10.35, 9.76, 10.47, 10.75, 11.64, 11.99, 12.08, 12.34,
        12.75, 12.9, 13.91, 13.63, 13.99, 14.65, 15.44, 15.44, 15.88, 16.28, 16.4, 16.09, 16.86,
        17.08, 17.31, 17.92, 18.15, 18.69, 18.61, 18.8, 19.87, 20.15, 20.27, 20.48, 20.4, 20.81,
        21.19, 21.28, 22.38, 22.04, 22.59, 23.31, 23.78, 23.26, 24.26, 24.26, 25.02, 24.88,
    ]
    private static let batteryWell = [
        4.28, 4.48, 4.93, 5.14, 5.27, 5.32, 5.82, 5.56, 5.93, 6.1, 6.57, 6.77, 6.86, 7.02, 7.26,
        7.37, 7.91, 7.81, 8.03, 8.4, 8.83, 8.87, 9.13, 9.38, 9.48, 9.38, 9.81, 9.96, 10.13, 10.48,
        10.64, 10.96, 10.97, 11.12, 11.7, 11.88, 12.0, 12.16, 12.17, 12.43, 12.67, 12.77, 13.37,
        13.25, 13.58, 13.99, 14.29, 14.09, 14.63, 14.69, 15.13, 14.92,
    ]

    /// Of the weeks that have any, as the frames' bars have them.
    private static let hoursOfHeat: [Int: Double] = [
        3: 1, 6: 2, 11: 1, 19: 1, 20: 2, 21: 3, 22: 2, 23: 4, 24: 3, 25: 5, 26: 4, 27: 3, 28: 2,
        29: 3, 30: 1, 31: 2, 32: 1, 35: 1, 41: 1, 49: 1,
    ]

    /// No frame has them: they take the place of the swap. A year in which the Mac grew short of memory, or one in
    /// which it hardly did.
    private func hoursOfPressure(week: Int) -> Double {
        if self == .allIsWell { return week % 17 == 8 ? 1 : 0 }
        return week < 16 ? Double(week % 5 == 4 ? 1 : 0) : Double((week - 16) / 9 + week % 3)
    }

    private static let crashes = CrashCount(
        count: 8,
        newest: CrashReport(process: "swiftpm-testing-helper", date: newestCrash, origin: .user))

    /// The crash reports of each week, as the frames' bars have them: 8 in the last 30 days.
    private static let reportsOfWeeks: [Int: Int] = [
        1: 1, 4: 2, 6: 1, 10: 1, 13: 3, 14: 1, 17: 1, 22: 2, 25: 1, 29: 1, 32: 1, 35: 2, 39: 1,
        43: 1, 46: 1, 48: 2, 49: 1, 50: 3, 51: 2,
    ]

    /// All the reports of a week are on one day of it, the fourth from its end: that of the newest of them all.
    private func reports(week: Int, ago: Int) -> Int {
        ago % 7 == 3 ? Self.reportsOfWeeks[week] ?? 0 : 0
    }
}
