import Foundation

/// What the record says of the last 24 hours, for the Load view. It is new when a row is written.
public struct LoadDay: Equatable, Sendable {
    public static let barCount = 144
    public static let barLength = 600.0
    public static let length = Double(barCount) * barLength

    /// The last whole minute. The bars end here.
    public let end: Date
    /// The highest load that was read in each ten minutes, the oldest first. Nothing where there is no row. The last one
    /// has the load now in it too.
    public let loads: [Double?]
    /// Whether a row of the record lies in each of these ten minutes. The load now is no row.
    let hasRow: [Bool]
    /// Whether the last bar is now.
    public let isLit: Bool
    /// Nothing when nothing is known of the Mac.
    public let cores: Int?
    public let peaks: [Peak]
    /// Nothing without a history.
    public let historyBegan: Date?
    /// The CPU time of each process over the last day, by name.
    public let cpuTimes: [String: Duration]

    public init(
        rows: [Minute] = [], peaks: [Peak] = [], at moment: Date, now: Load? = nil,
        cores: Int? = nil, historyBegan: Date? = nil, cpuTimes: [String: Duration] = [:]
    ) {
        end = Date(timeIntervalSince1970: (moment.timeIntervalSince1970 / 60).rounded(.down) * 60)
        var loads = LoadBars.highest(
            of: rows, from: end - Self.length, count: Self.barCount,
            each: .seconds(Self.barLength))
        hasRow = loads.map { $0 != nil }
        if let now { loads[Self.barCount - 1] = max(loads[Self.barCount - 1] ?? 0, now.oneMinute) }
        self.loads = loads
        isLit = now != nil
        self.cores = cores
        self.peaks = peaks
        self.historyBegan = historyBegan
        self.cpuTimes = cpuTimes
    }

    /// When the first bar begins.
    public var start: Date { end - Self.length }
}
