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
        4.77, 4.839, 3.998, 3.976, 4.269, 4.822, 3.806, 5.491, 4.915, 5.065, 4.163, 4.181, 4.635,
        4.811, 4.704, 5.061, 3.909, 5.002, 4.965, 4.415, 3.631, 4.22, 4.046, 3.93, 2.609, 3.25,
        2.804, 2.92, 3.019, 2.73, 2.826, 2.609, 3.024, 4.781, 3.696, 3.761, 4.041, 4.2, 4.793, 6.1,
        13.2, 7.4, 3.739, 4.709, 4.356, 3.765, 3.526, 4.744, 3.746, 4.198, 3.535, 4.787, 4.944,
        3.643, 1.246, 1.291, 1.237, 1.787, 1.45, 1.341, 1.661, 1.119, 1.444, 0.713, 0.987, 1.081,
        1.057, 0.978, 0.856, 2.4, 1.9, 0.987, 0.783, 1.067, 1.085, 0.806, 1.156, 0.722, 0.778,
        1.144, 0.981, 0.919, 1.196, 0.987, 0.985, 0.756, 1.059, 0.861, 1.104, 1.013, 0.841, 0.885,
        1.031, 0.72, 0.756, 1.191, 0.743, 1.109, 0.761, 0.956, 0.911, 1.02, 2.852, 2.691, 2.631,
        2.974, 3.187, 2.587, 2.861, 2.357, 2.991, 2.591, 2.687, 2.367, 2.694, 2.698, 2.898, 4.096,
        4.972, 6.8, 9.2, 18.9, 17.1, 7.7, 5.9, 5.294, 4.457, 3.874, 4.504, 3.731, 4.139, 4.256,
        4.659, 4.665, 4.169, 4.444, 4.657, 4.256, 5.15, 4.133, 3.894, 4.596, 3.757, 4.3,
    ]
}
