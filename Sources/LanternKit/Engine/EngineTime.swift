import Foundation

/// One moment, by three clocks.
public struct Moment: Equatable, Sendable {
    /// The day and the time of day. Somebody can set this clock, so no stretch of time is measured with it.
    package let date: Date
    /// The time since a start of its own. It goes on while the Mac sleeps.
    package let elapsed: Duration
    /// The same, but it stands still while the Mac sleeps.
    package let awake: Duration

    public init(date: Date, elapsed: Duration, awake: Duration) {
        self.date = date
        self.elapsed = elapsed
        self.awake = awake
    }

    /// How long the Mac slept between an earlier moment and this one.
    func asleep(since earlier: Moment) -> Duration {
        (elapsed - earlier.elapsed) - (awake - earlier.awake)
    }
}

/// The time that the engine goes by. A test gives it one that it moves on by itself.
public protocol EngineTime: Sendable {
    var now: Moment { get }

    /// Waits until `Moment.elapsed` is there, or up to `tolerance` longer. It throws when its task is cancelled. A
    /// pretend time also ends, and then it throws an error of its own.
    func wait(until elapsed: Duration, tolerance: Duration) async throws
}

/// The time of this Mac.
public struct SystemTime: EngineTime {
    private let start = ContinuousClock.now
    private let awakeStart = SuspendingClock.now

    public init() {}

    public var now: Moment {
        Moment(
            date: Date(), elapsed: start.duration(to: .now), awake: awakeStart.duration(to: .now))
    }

    public func wait(until elapsed: Duration, tolerance: Duration) async throws {
        try await Task.sleep(
            until: start.advanced(by: elapsed), tolerance: tolerance, clock: .continuous)
    }
}
