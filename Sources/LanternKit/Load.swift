import Foundation

/// How much is asked of the CPU: the processes that ran or waited to run, on average.
public struct Load: Equatable, Sendable {
    public let oneMinute: Double
    public let fiveMinutes: Double
    public let fifteenMinutes: Double
    /// The cores of the Mac: a load above this number means that work waits.
    public let cores: Int

    public init(oneMinute: Double, fiveMinutes: Double, fifteenMinutes: Double, cores: Int) {
        self.oneMinute = oneMinute
        self.fiveMinutes = fiveMinutes
        self.fifteenMinutes = fifteenMinutes
        self.cores = cores
    }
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
