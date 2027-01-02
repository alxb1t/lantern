import Foundation
import LanternKit

/// The work of one loop of `make peak`: it asks all that it can of a core.
public enum BusyLoop {
    /// Goes round for so long, and only while the program that started it is there. When that one is gone, however it
    /// ended, the system gives the loop another parent: so no loop is ever left behind.
    public static func run(
        for duration: Duration, parent: Int32, currentParent: () -> Int32 = { getppid() },
        now: () -> ContinuousClock.Instant = { .now }
    ) {
        let end = now() + duration
        // Both looks are work too: there is nothing else to do between them.
        while currentParent() == parent, now() < end {}
    }
}
