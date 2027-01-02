import Foundation

/// A time in which the load was above the limit of the overload.
public struct Peak: Equatable, Sendable {
    /// From the first reading above the limit to the reading that saw the load below it again.
    package let stretch: DateInterval
    /// The highest load that was read in it.
    package let load: Double
    package let cores: Int
    /// The load is above the limit, or has not stayed below it for long enough. The end may still move.
    package let goesOn: Bool

    public init(stretch: DateInterval, load: Double, cores: Int, goesOn: Bool) {
        self.stretch = stretch
        self.load = load
        self.cores = cores
        self.goesOn = goesOn
    }

    /// The peaks in these rows, both with the oldest first.
    ///
    /// A peak ends when nobody saw the load above the limit for five minutes: it stayed below it, or the Mac slept,
    /// or nothing was read. Its end is where it was last seen above it. So a peak goes on over a short sleep, and
    /// never through hours that nobody saw. A short one is not marked.
    static func peaks(in rows: some Sequence<Minute>, seenAt now: Date) -> [Peak] {
        let rest = Limits.peakIsOver / .seconds(1)
        var peaks: [Peak] = []
        for row in rows {
            guard let overload = row.overload else { continue }
            var start = overload.start
            var load = row.load
            if let last = peaks.last, start.timeIntervalSince(last.stretch.end) < rest {
                peaks.removeLast()
                start = last.stretch.start
                load = max(load, last.load)
            }
            peaks.append(
                Peak(
                    stretch: DateInterval(start: start, end: max(start, overload.end)), load: load,
                    cores: row.cores, goesOn: now.timeIntervalSince(overload.end) < rest))
        }
        return peaks.filter { $0.stretch.duration >= Limits.shortestPeak / .seconds(1) }
    }
}
