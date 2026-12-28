import Foundation

/// The load over a time as bars of one length, the oldest first. The last one is now.
public struct LoadBars: Equatable, Sendable {
    /// The highest load that was read in the time of each bar. Nothing where there is no row.
    public let loads: [Double?]
    /// A load above this number means that work waited.
    public let cores: Int

    public init(loads: [Double?], cores: Int) {
        self.loads = loads
        self.cores = cores
    }

    /// The bars begin at full minutes of the clock, so that a row stays in its bar until the bar has moved out. A row that
    /// lies in two of them counts in both: when in it the highest load was read is not known.
    init(_ rows: [Minute], and now: Now, count: Int, each length: Duration) {
        let seconds = length / .seconds(1)
        let end = (now.date.timeIntervalSince1970 / seconds).rounded(.down) * seconds + seconds
        let start = Date(timeIntervalSince1970: end - Double(count) * seconds)
        var loads = [Double?](repeating: nil, count: count)
        loads[count - 1] = now.load.oneMinute
        for row in rows {
            let first = (row.start.timeIntervalSince(start) / seconds).rounded(.down)
            // A row can have no length: on a full step it would end before the bar that it begins in.
            let last = max(first, (row.end.timeIntervalSince(start) / seconds).rounded(.up) - 1)
            guard last >= 0, first < Double(count) else { continue }
            for bar in Int(max(first, 0))...Int(min(last, Double(count - 1))) {
                loads[bar] = max(loads[bar] ?? 0, row.load)
            }
        }
        self.init(loads: loads, cores: now.load.cores)
    }
}

extension LoadBars {
    /// The chart of the popover: 30 bars of two minutes.
    static func lastHour(_ rows: [Minute], and now: Now) -> LoadBars {
        LoadBars(rows, and: now, count: 30, each: .seconds(120))
    }
}
