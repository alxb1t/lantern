import Foundation
import LanternPretend
import Synchronization
import Testing

@testable import LanternKit

/// A disk of which a test sets how much is free, and counts how often it was asked.
private final class FreeSpace: Sendable {
    private let free = Mutex<Int?>(200)
    private let bytes: Int
    let asked = Counter()

    init(bytes: Int = 1_000) { self.bytes = bytes }

    func set(_ bytes: Int?) { free.withLock { $0 = bytes } }

    var reader: PretendReader<Disk> {
        PretendReader { [self] in
            asked.add()
            return free.withLock(\.self).map { Disk(bytes: bytes, freeBytes: $0) }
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

private let gigabyte = 1_000_000_000

/// A block more or less at each reading is the way of a Mac in use: no screen shows it (plan 12, row 10).
@Test(.timeLimit(.minutes(2))) func theFreeSpaceIsToldOnlyWhenWhatAScreenShowsOfItIsAnother()
    async throws
{
    let space = FreeSpace(bytes: 500 * gigabyte)
    space.set(200 * gigabyte)
    let trial = try await EngineTrial(changing: { $0.disk = space.reader })
    var told: [Int] = []

    // The first answer, the same again, a block less, and then a gigabyte less, which the words show.
    for free in [200 * gigabyte, 200 * gigabyte, 200 * gigabyte - 4_096, 199 * gigabyte] {
        space.set(free)
        told.append(await trial.told(in: .seconds(60)).count { $0 == .disk })
    }

    #expect(told == [1, 0, 0, 1])
    // The view still has it as it was read.
    #expect(
        await trial.engine.diskState.disk
            == .read(Disk(bytes: 500 * gigabyte, freeBytes: 199 * gigabyte)))
}

/// A tenth of the disk and more is *ok*, less is *watch*: a block may make that difference, in the same words.
@Test(.timeLimit(.minutes(2))) func aStateThatChangesIsToldThoughTheWordsDoNot() async throws {
    let space = FreeSpace(bytes: 500 * gigabyte)
    space.set(50 * gigabyte)
    let trial = try await EngineTrial(changing: { $0.disk = space.reader })
    await trial.run(for: .seconds(60))

    space.set(50 * gigabyte - 4_096)
    let told = await trial.told(in: .seconds(120))

    #expect(told.count { $0 == .disk } == 1)
    #expect(await trial.engine.overview.status(of: .disk) == .watch)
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

@Test(.timeLimit(.minutes(2))) func aDiskThatCannotBeReadIsNotAvailableOnceThatIsKnown()
    async throws
{
    let space = FreeSpace()
    space.set(nil)
    let trial = try await EngineTrial(changing: { $0.disk = space.reader })

    let told = await trial.told(in: .seconds(60))

    #expect(await trial.engine.diskState.disk == .notAvailable)
    #expect(told.count { $0 == .disk } == 1)
}

/// A question of the disk that never ends is not asked again, and holds up no other reading. Two ask for the disk,
/// each by itself: the free space with each load, and the health for its record. So one that hangs gets one question
/// of each, and no third.
@Test(.timeLimit(.minutes(2)))
func aDiskThatHangsHoldsUpNoOther() async throws {
    let end = DispatchSemaphore(value: 0)
    defer { for _ in 0..<100 { end.signal() } }
    var patience = Duration.milliseconds(250)
    var rows = 0
    var asked = 0
    // On a slow machine the load may come later than the limit too, and a question may not have begun: then all get
    // more.
    while rows < 3 || asked < 2 {
        patience *= 2
        var mac = Mac.pretend()
        let questions = Counter()
        mac.disk = PretendReader {
            questions.add()
            end.wait()
            return nil
        }
        let time = PretendTime()
        let folder = try TemporaryFolder()
        let engine = try Engine(mac: mac, folder: folder.url, time: time, patience: patience)

        time.give(.seconds(180))
        await engine.run()

        rows = try await engine.minutes(over: .hour).count
        asked = questions.value
    }
    #expect(asked == 2)
}
