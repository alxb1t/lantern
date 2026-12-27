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
    public init() {}

    public func read() -> Reading<Load> {
        var averages = [Double](repeating: 0, count: 3)
        let given = getloadavg(&averages, 3)
        let load =
            given == 3
            ? Load(
                oneMinute: averages[0], fiveMinutes: averages[1], fifteenMinutes: averages[2],
                cores: ProcessInfo.processInfo.processorCount) : nil
        return Reading(load, how: "getloadavg, ProcessInfo")
    }
}
