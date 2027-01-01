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

@Test(.timeLimit(.minutes(2))) func theRefusedPlacesAreReadOnceMoreIntoTheLastScan() async throws {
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

/// Two threads at once would be two places at once, often the same one.
@Test(.timeLimit(.minutes(2)))
func aScanEndsTheReadingOfTheRefusedPlaces() async throws {
    let scanner = GateScanner(refused, holding: [path(.docker)])
    defer { scanner.open() }
    let trial = try await EngineTrial(changing: { $0.folders = scanner })
    scanner.letGo(path(.docker))
    await trial.engine.scan()
    await trial.engine.settle()
    _ = await scanner.arrival()
    let engine = trial.engine
    let again = Task { await engine.readRefusedAgain() }
    #expect(await scanner.arrival() == path(.docker))
    // One that is out is enough: this comes back at once.
    await engine.readRefusedAgain()

    // The scan stands at the same folder, and the reading before it is told to stop there.
    await engine.scan()
    // Its thread hears of it at its next question. A limit, so that a failure does not hang.
    do {
        try await wait(within: .seconds(30)) { !scanner.cut.isEmpty }
    } catch is StillWaiting {}

    #expect(scanner.cut == [path(.docker)])
    #expect(await engine.diskState.progress != nil)
    scanner.open()
    await again.value
    await engine.settle()
}

/// macOS may be asking about a folder: the thread then does not ask whether to go on, and its answer comes late.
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

    let waiting = try #require(scanner.lift(path(.docker)))
    defer { waiting.signal() }
    time.pass(.seconds(60))
    await engine.scan()
    await engine.settle()
    await again.value
    let newer = try #require(await engine.diskState.last)
    #expect(newer.start == time.now.date)

    scanner.now(PretendFolderScanner([path(.docker): used(1), path(.downloads): used(1)]))
    waiting.signal()

    #expect(await engine.diskState.last == newer)
}

/// The reading of the refused places ends as a scan begins, so from outside no answer comes that late. The second
/// lock on it is tried by itself.
@Test func anAnswerForAnotherScanThanTheLastIsLeftOut() async throws {
    let trial = try await EngineTrial(changing: { $0.folders = GateScanner(refused) })
    await trial.engine.scan()
    await trial.engine.settle()
    let last = try #require(await trial.engine.diskState.last)
    func answer() -> AsyncStream<ScanStep> {
        AsyncStream {
            $0.yield(.place(.docker, used(7)))
            $0.finish()
        }
    }

    await trial.engine.take(answer(), into: last.start - 60)
    #expect(await trial.engine.diskState.last == last)

    await trial.engine.take(answer(), into: last.start)
    #expect(await trial.engine.diskState.last?.places[.docker]?.answer == used(7))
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
