import Foundation
import LanternKit

/// The states of the popover that the design has a frame of, each with the figures of its frame.
public enum PopoverScene: String, CaseIterable, Sendable {
    case normal, warnings
    case firstDay = "first-day"
    case allIsWell = "all-is-well"
    case onBattery = "on-battery"
    case noData = "no-data"

    /// That of the file, without the appearance.
    public var frame: String { "popover-\(rawValue)" }

    /// The clock of the frames.
    public static let clock = ClockStyle(has24Hours: true, timeZone: .gmt)

    public var overview: Overview {
        switch self {
        case .normal:
            Overview(
                now: Self.now(load: 4.3), lastHour: Self.hour(Self.atWork),
                disk: Self.disk(free: 86), services: .read(UnwellServices(failing: 1)),
                health: Self.battery(80, memory: .warning))
        case .warnings:
            Overview(
                now: Self.now(load: 18.9), lastHour: Self.hour(Self.building),
                disk: Self.disk(free: 19), services: .read(UnwellServices(crashLooping: 1)),
                health: Self.battery(62, "Service Recommended"))
        case .firstDay:
            Overview(
                now: Self.now(load: 4.1, at: (13, 44, 10)), disk: Self.disk(free: 86),
                services: .read(UnwellServices(failing: 1)),
                health: Self.battery(80, memory: .warning))
        case .allIsWell:
            Overview(
                now: Self.now(load: 2.7), lastHour: Self.hour(Self.quiet),
                disk: Self.disk(free: 212), services: .read(UnwellServices()),
                health: Self.battery(91))
        case .onBattery:
            Overview(
                now: Self.now(load: 2.7, at: (14, 27, 0), isOnMains: false),
                lastHour: Self.hour(Self.quiet, until: (14, 26, 0)), disk: Self.disk(free: 86),
                services: .read(UnwellServices(failing: 1)),
                health: Self.battery(80, memory: .warning))
        case .noData: Overview()
        }
    }

    /// On the day of the frames, the 26th of December 2026.
    static func date(_ time: (hour: Int, minute: Int, second: Int)) -> Date {
        Day(number: 20_261_226).start(in: .gmt)
            + Double(time.hour * 3_600 + time.minute * 60 + time.second)
    }

    private static func now(
        load: Double, at time: (Int, Int, Int) = (14, 32, 5), isOnMains: Bool = true
    ) -> Now {
        Now(
            date: date(time),
            load: Load(oneMinute: load, fiveMinutes: load, fifteenMinutes: load, cores: 10),
            levelSince: date((10, 41, 0)), isOnMains: isOnMains)
    }

    private static func disk(free: Int) -> Answer<Disk> {
        .read(Disk(bytes: 460_000_000_000, freeBytes: free * 1_000_000_000))
    }

    /// With the pressure of the memory beside it, where that is what the health has to show: the swap of the frames.
    private static func battery(
        _ percent: Int, _ condition: String = "Normal", memory pressure: MemoryPressure? = nil
    ) -> Answer<Health> {
        let battery = Battery(cycles: 244, capacityPercent: percent, condition: condition)
        let memory = pressure.map {
            MemoryUse(pressure: $0, memory: Self.memory(swap: 6.8, of: 8))
        }
        return .read(
            Health(
                battery: Dated(battery, date: date((9, 0, 0))),
                memory: memory.map { Dated($0, date: date((9, 0, 0))) }))
    }

    /// A Mac of 16 GB with so many gigabytes of its swap in use.
    static func memory(swap used: Double, of gigabytes: Int) -> Memory {
        Memory(
            bytes: 16 << 30, swapBytes: gigabytes << 30, swapUsedBytes: Int(used * Double(1 << 30)))
    }

    /// Rows of two minutes, one for each bar of the chart but the last, which is now.
    private static func hour(
        _ loads: [Double], until time: (Int, Int, Int) = (14, 32, 0)
    ) -> [Minute] {
        let end = date(time)
        return loads.enumerated().map { place, load in
            let start = end - Double(loads.count - place) * 120
            return Minute(start: start, end: start + 120, load: load, cores: 10)
        }
    }

    // The bars of the frames.
    private static let atWork = [
        4.04, 4.02, 3.96, 4.39, 4.39, 3.42, 5.06, 4.51, 4.64, 4.15, 4.63, 4.89, 3.98, 4.91, 5.06,
        4.7, 3.66, 4.42, 4.28, 4.9, 4.87, 3.8, 4.72, 4.34, 4.89, 4.58, 4.67, 4.83, 3.86,
    ]
    private static let building = [
        4.75, 4.73, 4.66, 5.17, 5.16, 4.03, 5.95, 5.31, 5.46, 4.88, 5.45, 5.74, 4.68, 5.78, 5.94,
        5.53, 9.46, 10.81, 10.55, 18.76, 18.74, 17.47, 18.55, 18.11, 18.74, 18.39, 18.5, 18.68,
        17.54,
    ]
    private static let quiet = [
        2.35, 2.34, 2.3, 2.6, 2.6, 1.92, 3.07, 2.69, 2.78, 2.43, 2.77, 2.95, 2.3, 2.97, 3.07, 2.82,
        2.08, 2.62, 2.52, 2.96, 2.94, 2.18, 2.83, 2.57, 2.95, 2.74, 2.8, 2.91, 2.22,
    ]
}
