import Foundation
import LanternPretend
import Testing

@testable import LanternKit

private func path(_ place: KnownPlace) -> String { place.path(in: Mac.pretendHome) }

private func used(_ bytes: Int) -> FolderAnswer {
    .read(FolderUse(bytes: bytes, lastUsed: Date(second: 1_798_000_000)))
}

/// Two places are refused.
private let refused = PretendFolderScanner([
    path(.appCaches): used(900), path(.docker): .notAllowed, path(.downloads): .notAllowed,
])

/// The user has allowed one of them, and something else has grown.
private let allowed = PretendFolderScanner([
    path(.appCaches): used(5), path(.docker): .notAllowed, path(.downloads): used(700),
])

@Test func theRefusedPlacesAreReadOnceMoreIntoTheLastScan() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    let scanner = GateScanner(refused)
    let first: DiskScan
    let second: DiskScan
    do {
        let trial = try await EngineTrial(
            in: folder, time: time, changing: { $0.folders = scanner })
        await trial.engine.scan()
        await trial.engine.settle()
        first = try #require(await trial.engine.diskState.last)
        let before = scanner.asked.count
        scanner.now(allowed)
        time.pass(.seconds(60))
        let changes = await trial.engine.changes()

        await trial.engine.readRefusedAgain()

        #expect(Array(scanner.asked.dropFirst(before)) == [path(.docker), path(.downloads)])
        second = try #require(await trial.engine.diskState.last)
        #expect(second.places[.downloads] == PlaceReading(used(700), date: time.now.date))
        #expect(second.places[.docker]?.answer == .notAllowed)
        // All else is as the scan found it.
        #expect(second.places[.appCaches] == first.places[.appCaches])
        #expect(second.start == first.start && second.end == first.end)
        #expect(await trial.engine.diskState.progress == nil)
        #expect(await changes.untilNow() == [.scan, .scan])
    }

    let after = try await EngineTrial(in: folder, time: time)
    #expect(await after.engine.diskState.last == second)
}

@Test func withoutAScanNothingIsReadOnceMore() async throws {
    let scanner = GateScanner(refused)
    let trial = try await EngineTrial(changing: { $0.folders = scanner })

    await trial.engine.readRefusedAgain()

    #expect(scanner.asked == [])
}

@Test(.timeLimit(.minutes(2)))
func nothingIsReadOnceMoreWhileAScanRuns() async throws {
    let scanner = GateScanner(refused, holding: [path(.appCaches)])
    defer { scanner.open() }
    let trial = try await EngineTrial(changing: { $0.folders = scanner })
    scanner.letGo(path(.appCaches))
    await trial.engine.scan()
    await trial.engine.settle()
    _ = await scanner.arrival()
    await trial.engine.scan()
    _ = await scanner.arrival()
    let before = scanner.asked.count

    await trial.engine.readRefusedAgain()

    #expect(scanner.asked.count == before)
    scanner.letGo(path(.appCaches))
    await trial.engine.settle()
}

/// macOS may ask again about a folder, and its answer comes late: a newer scan knows better by then.
@Test(.timeLimit(.minutes(2)))
func anAnswerThatComesAfterANewerScanIsLeftOut() async throws {
    let scanner = GateScanner(refused, holding: [path(.docker)], isDeaf: true)
    defer { scanner.open() }
    let time = PretendTime()
    let trial = try await EngineTrial(time: time, changing: { $0.folders = scanner })
    scanner.letGo(path(.docker))
    await trial.engine.scan()
    await trial.engine.settle()
    _ = await scanner.arrival()
    let engine = trial.engine
    let again = Task { await engine.readRefusedAgain() }
    #expect(await scanner.arrival() == path(.docker))
    // One that is out is enough: this comes back at once.
    await engine.readRefusedAgain()

    // A new scan, which the one that waits does not hold up.
    let waiting = try #require(scanner.lift(path(.docker)))
    defer { waiting.signal() }
    time.pass(.seconds(60))
    let changes = await engine.changes()
    await engine.scan()
    for await change in changes where change == .scan {
        if await engine.diskState.progress == nil { break }
    }
    let newer = try #require(await engine.diskState.last)
    #expect(newer.start == time.now.date)

    scanner.now(PretendFolderScanner([path(.docker): used(1), path(.downloads): used(1)]))
    waiting.signal()
    await again.value

    #expect(await engine.diskState.last == newer)
}

@Test(.timeLimit(.minutes(2)))
func theEngineEndsAtOnceWhileMacOSAsksAboutARefusedFolder() async throws {
    let scanner = GateScanner(refused, holding: [path(.docker)], isDeaf: true)
    defer { scanner.open() }
    let trial = try await EngineTrial(changing: { $0.folders = scanner })
    scanner.letGo(path(.docker))
    await trial.engine.scan()
    await trial.engine.settle()
    _ = await scanner.arrival()
    let engine = trial.engine
    let again = Task { await engine.readRefusedAgain() }
    _ = await scanner.arrival()

    trial.time.beforeEachWait {}
    await trial.run(for: .seconds(1))
    await again.value

    #expect(await engine.diskState.last?.places[.docker]?.answer == .notAllowed)
}
