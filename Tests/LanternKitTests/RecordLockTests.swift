import Foundation
import Testing

@testable import LanternKit

/// The record of a copy that is ending: its lock is not free yet (plan 12, D4).
private final class Held: @unchecked Sendable {
    private var record: Record?

    init(in folder: TemporaryFolder) throws {
        record = try Record(folder: folder.url)
    }

    /// A thread of its own: the queues that all share may give a block no thread while the long tests keep every core
    /// busy, and the wait would be over before the lock was let go of.
    func letGo(after time: Duration) {
        Thread.detachNewThread {
            Thread.sleep(forTimeInterval: time / .seconds(1))
            self.record = nil
        }
    }
}

@Test func aRecordWhoseLockIsLetGoOfAfterAWhileIsOpened() throws {
    let folder = try TemporaryFolder()
    let held = try Held(in: folder)
    held.letGo(after: .milliseconds(300))

    // A minute is for a slow machine: the lock is free long before.
    #expect(throws: Never.self) {
        try Record(folder: folder.url, waitingForALock: .seconds(60))
    }
}

@Test func aRecordThatStaysHeldIsInUseAfterTheWait() throws {
    let folder = try TemporaryFolder()
    let held = try Held(in: folder)
    let start = ContinuousClock.now

    // With the wait of the app.
    #expect(throws: RecordError.inUse) { try Record(folder: folder.url) }

    #expect(ContinuousClock.now - start >= .seconds(2))
    withExtendedLifetime(held) {}
}
