import Foundation
import LanternPretend
import Synchronization
import Testing

@testable import LanternKit

/// A disk of which a test sets how much is free, and counts how often it was asked.
private final class FreeSpace: Sendable {
    private let free = Mutex<Int?>(200)
    let asked = Counter()

    func set(_ bytes: Int?) { free.withLock { $0 = bytes } }

    var reader: PretendReader<Disk> {
        PretendReader { [self] in
            asked.add()
            return free.withLock(\.self).map { Disk(bytes: 1_000, freeBytes: $0) }
        }
    }
}

private func disk(_ free: Int) -> Answer<Disk> { .read(Disk(bytes: 1_000, freeBytes: free)) }

@Test func theFreeSpaceIsReadWithEachReadingOfTheLoad() async throws {
    let space = FreeSpace()
    let trial = try await EngineTrial(changing: { $0.disk = space.reader })
    #expect(await trial.engine.diskState.disk == .notReadYet)

    await trial.run(for: .seconds(60))
    #expect(await trial.engine.diskState.disk == disk(200))

    space.set(150)
    await trial.run(for: .seconds(60))

    // The view, the popover and the sidebar say the same.
    #expect(await trial.engine.diskState.disk == disk(150))
    #expect(await trial.engine.overview.disk == disk(150))
    #expect(await trial.engine.health.disk?.value == Disk(bytes: 1_000, freeBytes: 150))
}

@Test func theFreeSpaceIsToldOnlyWhenItIsAnother() async throws {
    let space = FreeSpace()
    let trial = try await EngineTrial(changing: { $0.disk = space.reader })

    let first = await trial.told(in: .seconds(60))
    let same = await trial.told(in: .seconds(60))
    space.set(150)
    let other = await trial.told(in: .seconds(60))
    space.set(150)
    let again = await trial.told(in: .seconds(60))

    #expect(first.count { $0 == .disk } == 1)
    #expect(!same.contains(.disk))
    #expect(other.count { $0 == .disk } == 1)
    #expect(!again.contains(.disk))
}

/// The record gets it each hour, as before.
@Test func theRecordHasTheFreeSpaceOfEachHour() async throws {
    let space = FreeSpace()
    let trial = try await EngineTrial(changing: { $0.disk = space.reader })
    await trial.run(for: .seconds(60))

    space.set(150)
    await trial.run(for: .seconds(600))
    #expect(
        try await trial.engine.healthTrend(days: 1).map { $0.health.disk?.value.freeBytes } == [200]
    )

    await trial.run(for: .seconds(3_600))
    #expect(
        try await trial.engine.healthTrend(days: 1).map { $0.health.disk?.value.freeBytes } == [150]
    )
}

@Test func aDiskThatCannotBeReadIsNotAvailableOnceThatIsKnown() async throws {
    let space = FreeSpace()
    space.set(nil)
    let trial = try await EngineTrial(changing: { $0.disk = space.reader })

    let told = await trial.told(in: .seconds(60))

    #expect(await trial.engine.diskState.disk == .notAvailable)
    #expect(told.count { $0 == .disk } == 1)
}

/// A question of the disk that never ends is not asked again, and holds up no other reading.
@Test(.timeLimit(.minutes(2)))
func aDiskThatHangsHoldsUpNoOther() async throws {
    let end = DispatchSemaphore(value: 0)
    defer { for _ in 0..<100 { end.signal() } }
    var patience = Duration.milliseconds(250)
    var rows = 0
    // On a slow machine the load may come later than the limit too: then all get more.
    while rows < 3 {
        patience *= 2
        var mac = Mac.pretend()
        mac.disk = PretendReader {
            end.wait()
            return nil
        }
        let time = PretendTime()
        let folder = try TemporaryFolder()
        let engine = try Engine(mac: mac, folder: folder.url, time: time, patience: patience)

        time.give(.seconds(180))
        await engine.run()

        rows = try await engine.minutes(over: .hour).count
    }
}
