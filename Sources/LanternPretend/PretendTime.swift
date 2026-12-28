import Foundation
import LanternKit
import Synchronization

/// The engine's time as a test moves it. Nobody waits: each wait is over at once, and has moved the clocks to where
/// it was to end. So an engine runs through a month in a moment, and does the same each time.
public final class PretendTime: EngineTime {
    /// The time that the test gave is up.
    public struct IsUp: Error {}

    private struct Clocks {
        var now: Moment
        var end: Duration
    }
    private let clocks: Mutex<Clocks>
    private let late: Duration

    /// Starts on the last day of 2026, at eleven in Greenwich. Each wait ends as much later as `late` says.
    public init(
        date: Date = Date(timeIntervalSince1970: 1_798_714_800), late: Duration = .zero
    ) {
        self.late = late
        clocks = Mutex(
            Clocks(now: Moment(date: date, elapsed: .zero, awake: .zero), end: .zero))
    }

    public var now: Moment { clocks.withLock(\.now) }

    /// Lets the time go on for this long. A wait that ends later finds that the time is up.
    public func give(_ duration: Duration) {
        clocks.withLock { $0.end = $0.now.elapsed + duration }
    }

    /// Moves the clocks, with nobody at work.
    public func pass(_ duration: Duration) {
        clocks.withLock { $0.now = $0.now + duration }
    }

    public func wait(until elapsed: Duration, tolerance: Duration) async throws {
        try Task.checkCancellation()
        try clocks.withLock { clocks throws(IsUp) in
            let target = max(clocks.now.elapsed, min(elapsed + late, clocks.end))
            clocks.now = clocks.now + (target - clocks.now.elapsed)
            if elapsed > clocks.end { throw IsUp() }
        }
    }
}

extension Moment {
    fileprivate static func + (moment: Moment, duration: Duration) -> Moment {
        Moment(
            date: moment.date + duration / .seconds(1), elapsed: moment.elapsed + duration,
            awake: moment.awake + duration)
    }
}
