import Foundation
import LanternKit

/// The states of the Load view that the design has a frame of, each with the figures of its frame.
public enum LoadScene: String, CaseIterable, Sendable {
    case now
    case firstDay = "first-day"
    case noData = "no-data"
    case onBattery = "on-battery"

    /// That of the file, without the appearance.
    public var frame: String { "load-\(rawValue)" }

    /// The state of the frame of the window round the view.
    public var overview: Overview {
        switch self {
        case .now, .firstDay: PopoverScene.normal.overview
        case .noData: PopoverScene.noData.overview
        case .onBattery: PopoverScene.onBattery.overview
        }
    }

    public var content: LoadContent {
        LoadContent(day, current, clock: PopoverScene.clock)
    }

    /// What was read last.
    private var current: Now? {
        guard let now = overview.now else { return nil }
        let percents =
            self == .onBattery ? [9, 7, 6, 4, 3, 2, 1] : [24, 18, 14, 11, 9, 6, 2]
        let processes = zip(Self.programs, percents).map { program, percent in
            ProcessUse(
                name: program.name, app: program.app, cpuTime: .seconds(percent),
                over: .seconds(100), residentBytes: program.residentBytes)
        }
        return Now(
            date: now.date, load: now.load, levelSince: now.levelSince, isOnMains: now.isOnMains,
            processes: processes)
    }

    /// What the record says. The bars are those of the frame, and the last one has the load that was read when the
    /// day was asked for.
    public var day: LoadDay {
        // The last whole minute.
        let end = PopoverScene.date((14, 32, 0))
        var loads = Self.loads
        switch self {
        case .now: break
        // On the first day only the last bars are there, and the load has gone on since they were read.
        case .firstDay: loads = [3.8, 4.6, 5.1, 4.4, 4.1]
        case .noData: loads = []
        case .onBattery: loads.replaceSubrange(138..., with: [3.6, 3.2, 2.9, 2.8, 2.6, 2.7])
        }
        let began = self == .firstDay ? PopoverScene.date((13, 44, 0)) : end - 1_000_000
        let first = end - Double(loads.count) * LoadDay.barLength
        // One row for each bar but the last, which is now.
        let rows = loads.dropLast().enumerated().map { place, load in
            let start = first + Double(place) * LoadDay.barLength
            return Minute(
                start: max(start, began), end: start + LoadDay.barLength, load: load, cores: 10)
        }
        let cpuTimes = zip(Self.programs, self == .firstDay ? Self.firstDayMinutes : Self.minutes)
            .map { ($0.name, Duration.seconds($1 * 60)) }
        return LoadDay(
            rows: rows, peaks: self == .now || self == .onBattery ? Self.peaks : [], at: end,
            now: loads.last.map {
                Load(oneMinute: $0, fiveMinutes: $0, fifteenMinutes: $0, cores: 10)
            },
            cores: 10, historyBegan: self == .noData ? nil : began,
            cpuTimes: self == .noData ? [:] : Dictionary(uniqueKeysWithValues: cpuTimes))
    }

    private static let peaks = [
        Peak(
            stretch: DateInterval(
                start: PopoverScene.date((21, 8, 0)) - 86_400, duration: 11 * 60),
            load: 13.2, cores: 10, goesOn: false),
        Peak(
            stretch: DateInterval(start: PopoverScene.date((10, 41, 0)), duration: 16 * 60),
            load: 18.9, cores: 10, goesOn: false),
    ]

    private static let programs: [(name: String, app: String, residentBytes: Int)] = [
        ("zed", "Zed", 1_288_490_189),
        ("WindowServer", "macOS", 644_245_094),
        ("Safari Web Content", "Safari", 2_040_109_466),
        ("ecosystemd", "macOS", 96_468_992),
        ("com.docker.virtualization", "Docker", 2_254_857_830),
        ("ecosystemanalyticsd", "macOS", 67_108_864),
        ("trustd", "macOS", 42_991_616),
    ]
    private static let minutes = [101, 58, 62, 25, 47, 19, 9]
    private static let firstDayMinutes = [9, 6, 5, 4, 4, 2, 1]

    // The bars of `load-now`.
    private static let loads = [
        4.77, 4.84, 4.0, 3.98, 4.27, 4.82, 3.81, 5.49, 4.91, 5.06, 4.16, 4.18, 4.64, 4.81, 4.7,
        5.06, 3.91, 5.0, 4.96, 4.41, 3.63, 4.22, 4.05, 3.93, 2.61, 3.25, 2.8, 2.92, 3.02, 2.73,
        2.83, 2.61, 3.02, 4.78, 3.7, 3.76, 4.04, 4.2, 4.79, 6.1, 13.2, 7.4, 3.74, 4.71, 4.36,
        3.76, 3.53, 4.74, 3.75, 4.2, 3.54, 4.79, 4.94, 3.64, 1.25, 1.29, 1.24, 1.79, 1.45, 1.34,
        1.66, 1.12, 1.44, 0.71, 0.99, 1.08, 1.06, 0.98, 0.86, 2.4, 1.9, 0.99, 0.78, 1.07, 1.09,
        0.81, 1.16, 0.72, 0.78, 1.14, 0.98, 0.92, 1.2, 0.99, 0.99, 0.76, 1.06, 0.86, 1.1, 1.01,
        0.84, 0.89, 1.03, 0.72, 0.76, 1.19, 0.74, 1.11, 0.76, 0.96, 0.91, 1.02, 2.85, 2.69, 2.63,
        2.97, 3.19, 2.59, 2.86, 2.36, 2.99, 2.59, 2.69, 2.37, 2.69, 2.7, 2.9, 4.1, 4.97, 6.8,
        9.2, 18.9, 17.1, 7.7, 5.9, 5.29, 4.46, 3.87, 4.5, 3.73, 4.14, 4.26, 4.66, 4.66, 4.17,
        4.44, 4.66, 4.26, 5.15, 4.13, 3.89, 4.6, 3.76, 4.3,
    ]
}
