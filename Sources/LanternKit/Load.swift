import Foundation

/// How much is asked of the CPU: the processes that ran or waited to run, on average.
public struct Load: Equatable, Sendable {
    package let oneMinute: Double
    package let fiveMinutes: Double
    package let fifteenMinutes: Double
    /// The cores of the Mac: the limits of the level of the load are so many times this number.
    package let cores: Int

    public init(oneMinute: Double, fiveMinutes: Double, fifteenMinutes: Double, cores: Int) {
        self.oneMinute = oneMinute
        self.fiveMinutes = fiveMinutes
        self.fifteenMinutes = fifteenMinutes
        self.cores = cores
    }
}

/// How much the load asks of this Mac's cores.
package enum LoadLevel: Int, Comparable, Sendable {
    case calm
    case busy
    case overloaded

    init(_ load: Double, cores: Int) {
        self =
            load > Self.overloadLimit(cores: cores)
            ? .overloaded : load / Double(cores) >= Limits.busyLoad ? .busy : .calm
    }

    /// The limit of the overload as a load of a Mac with so many cores. It is worked out here alone (plan 10, D8).
    package static func overloadLimit(cores: Int) -> Double {
        Limits.overloadedLoad * Double(cores)
    }

    /// Whether a load of this level is overloaded. All that asks goes by it (plan 10, D7).
    var isOverloaded: Bool { self == .overloaded }

    /// The word for it on a screen.
    package var words: String {
        switch self {
        case .calm: "calm"
        case .busy: "busy"
        case .overloaded: "overloaded"
        }
    }

    package static func < (one: LoadLevel, other: LoadLevel) -> Bool {
        one.rawValue < other.rawValue
    }
}

extension Load {
    /// A load as every screen writes it, and the notification and VoiceOver: below 100 with one decimal, from 100 on as
    /// a whole number (plan 10, D10). What would be written `100.0` is a 100.
    package static func words(for load: Double) -> String {
        let tenths = String(format: "%.1f", load)
        return (Double(tenths) ?? load) < 100 ? tenths : String(format: "%.0f", load)
    }

    /// The level of the load over the last minute.
    package var level: LoadLevel { LoadLevel(oneMinute, cores: cores) }
}

/// The load as the system keeps it.
public struct SystemLoadReader: Reader {
    private let averages: @Sendable () -> [Double]?
    private let cores: @Sendable () -> Int

    /// Asks this Mac.
    public init() {
        self.init(
            averages: {
                var averages = [Double](repeating: 0, count: 3)
                return getloadavg(&averages, 3) == 3 ? averages : nil
            }, cores: { ProcessInfo.processInfo.processorCount })
    }

    /// Takes the averages as `getloadavg` fills them in, the one of the shortest time first.
    init(averages: @escaping @Sendable () -> [Double]?, cores: @escaping @Sendable () -> Int) {
        self.averages = averages
        self.cores = cores
    }

    public func read() -> Reading<Load> {
        let load = averages().map {
            Load(oneMinute: $0[0], fiveMinutes: $0[1], fifteenMinutes: $0[2], cores: cores())
        }
        return Reading(load, how: "getloadavg, ProcessInfo")
    }
}
