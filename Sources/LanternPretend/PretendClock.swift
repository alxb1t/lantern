import LanternKit
import Synchronization

/// A clock that moves on by one step each time it is looked at, so that all that is timed takes one step.
public final class PretendClock: Clock, Sendable {
    public typealias Instant = ContinuousClock.Instant

    private let step: Duration
    private let time = Mutex(ContinuousClock.now)

    public init(step: Duration) {
        self.step = step
    }

    public var now: Instant {
        time.withLock { time in
            time += step
            return time
        }
    }

    public var minimumResolution: Duration { step }

    public func sleep(until deadline: Instant, tolerance: Duration?) async throws {
        time.withLock { $0 = max($0, deadline) }
    }
}
