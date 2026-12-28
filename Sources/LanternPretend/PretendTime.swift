import Foundation
import LanternKit
import Synchronization

/// The engine's time as a test moves it. Nobody waits: each wait is over at once, and has moved the clocks to where
/// it was to end. So an engine runs through a month in a moment, and does the same each time.
public final class PretendTime: EngineTime {
    /// The time that the test gave is up.
    public struct IsUp: Error {}

    private struct Clocks {
        var elapsed = Duration.zero
        /// What the clock on the wall showed when the time began, as it is set now.
        var start: Date
        var end = Duration.zero
    }
    private let clocks: Mutex<Clocks>
    private let late: Duration
    private let asleep: [Range<Duration>]
    private let work = Mutex<(@Sendable () async -> Void)?>(nil)

    /// Starts on the last day of 2026, at eleven in Greenwich. Each wait ends as much later as `late` says. The Mac
    /// sleeps in these stretches of `Moment.elapsed`, the first one first: a wait that is to end in one ends when it
    /// is over.
    public init(
        date: Date = Date(timeIntervalSince1970: 1_798_714_800), late: Duration = .zero,
        asleep: [Range<Duration>] = []
    ) {
        self.late = late
        self.asleep = asleep
        clocks = Mutex(Clocks(start: date))
    }

    public var now: Moment {
        let (start, elapsed) = clocks.withLock { ($0.start, $0.elapsed) }
        let slept = asleep.reduce(.zero) { slept, stretch in
            slept + max(.zero, min(elapsed, stretch.upperBound) - stretch.lowerBound)
        }
        return Moment(
            date: start + elapsed / .seconds(1), elapsed: elapsed, awake: elapsed - slept)
    }

    /// Lets the time go on for this long. A wait that ends later finds that the time is up.
    public func give(_ duration: Duration) {
        clocks.withLock { $0.end = $0.elapsed + duration }
    }

    /// Moves the clocks, with nobody at work.
    public func pass(_ duration: Duration) {
        clocks.withLock { $0.elapsed += duration }
    }

    /// Sets the clock on the wall forward by this many seconds, or back. The others do not follow.
    public func setClock(by seconds: Double) {
        clocks.withLock { $0.start += seconds }
    }

    /// Does this at the start of each wait, before the clocks move: what goes on beside the engine's round, and has to
    /// be over by then.
    public func beforeEachWait(_ work: @escaping @Sendable () async -> Void) {
        self.work.withLock { $0 = work }
    }

    public func wait(until elapsed: Duration, tolerance: Duration) async throws {
        await work.withLock(\.self)?()
        try Task.checkCancellation()
        var target = elapsed + late
        if let sleep = asleep.first(where: { $0.contains(target) }) { target = sleep.upperBound }
        try clocks.withLock { clocks throws(IsUp) in
            clocks.elapsed = max(clocks.elapsed, min(target, clocks.end))
            if target > clocks.end { throw IsUp() }
        }
    }
}
