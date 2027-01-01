import Foundation

/// What a running copy says to a second.
public enum CopyAnswer: UInt8, Sendable {
    case opens = 1
    /// It is about to end: the second waits for that, and is the first then.
    case ends = 2
}

/// The port under the app's name, as a start needs it. `OneCopy` has the real one.
@MainActor
public protocol CopyPort {
    /// The port once it is this copy's.
    associatedtype Held
    /// Asks whoever has the name to open its window. Nothing when nobody has it, or says nothing in that time.
    func ask(for time: Duration) -> CopyAnswer?
    /// Nothing when somebody has the name.
    func take() -> Held?
}

/// How one start of the app ends, before anything else of it is there (plan 11, D7). The lock says whether a copy
/// runs. The port only asks that one for its window.
@MainActor
public enum CopyStart<Held> {
    /// No other runs. Without a port somebody else has the name, and nobody can ask this copy for its window.
    case first(Held?)
    /// Another runs, and opens its window.
    case second
    /// Another runs, and says nothing.
    case noAnswer

    /// It waits when it has to, and no longer than it has patience; with the lock taken, the port has its second
    /// also when that is over. Without a lock, where none can be had, the port
    /// alone says whether a copy runs: whoever answers on it is one. A lock that fails is told of in `trouble`, and
    /// the start goes on without it.
    public static func of<Port: CopyPort>(
        lock: CopyLock?, port: Port, patience: Duration, trouble: (any Error) -> Void
    ) -> Self where Port.Held == Held {
        var lock = lock
        let end = ContinuousClock.now + patience
        while true {
            var isLockTaken = false
            if let held = lock {
                do { isLockTaken = try held.take() } catch {
                    trouble(error)
                    lock = nil
                }
            }
            if isLockTaken {
                return .first(take(port, until: ContinuousClock.now + .seconds(1)))
            }
            // The lock has had its turn also when the patience is over.
            let left = end - ContinuousClock.now
            guard left > .zero else { return .noAnswer }
            // A second at most: one that holds the name and says nothing may be the copy that is just going, and its
            // lock is to be tried between the questions.
            if port.ask(for: min(left, .seconds(1))) == .opens { return .second }
            if lock == nil, let held = port.take() { return .first(held) }
            Thread.sleep(forTimeInterval: 0.1)
        }
    }

    /// A copy that has just ended may still have the name for a moment.
    private static func take<Port: CopyPort>(
        _ port: Port, until end: ContinuousClock.Instant
    ) -> Held? where Port.Held == Held {
        while true {
            if let held = port.take() { return held }
            guard ContinuousClock.now < end else { return nil }
            Thread.sleep(forTimeInterval: 0.1)
        }
    }
}
