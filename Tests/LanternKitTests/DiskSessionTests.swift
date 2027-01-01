import Foundation
import LanternPretend
import Synchronization
import Testing

@testable import LanternKit

private let clock = ClockStyle(has24Hours: true, timeZone: .gmt)

private func path(_ place: KnownPlace) -> String { place.path(in: Mac.pretendHome) }

private func used(_ bytes: Int) -> FolderAnswer {
    .read(FolderUse(bytes: bytes, lastUsed: Date(second: 1_798_700_000)))
}

private let code = "\(Mac.pretendHome)/Developer"

/// Four projects, so that the short list is not the whole one: the biggest is the one touched last. The Downloads are
/// refused.
private let folders = PretendFolderScanner(
    [path(.toolCaches): used(2_000_000_000), path(.downloads): .notAllowed, code: used(0)],
    projects: [
        code: (1...4).map {
            DependencyProject(
                path: "\(code)/loom-\($0)", folders: 1, bytes: $0 * 1_000,
                lastTouched: Date(second: 1_790_000_000 + $0))
        }
    ])

/// What the view was told, in its order.
@MainActor
private final class Shown {
    var all: [DiskContent] = []
    var last: DiskContent? { all.last }
}

/// The pauses that the view asked for, each of which lasts until the test ends it.
private final class Pauses: Sendable {
    private let gates = Mutex<[(Duration, AsyncStream<Void>.Continuation)]>([])
    var durations: [Duration] { gates.withLock { $0.map(\.0) } }

    func wait(_ duration: Duration) async {
        let (ends, end) = AsyncStream<Void>.makeStream()
        gates.withLock { $0.append((duration, end)) }
        for await _ in ends {}
    }

    func end(_ place: Int) {
        gates.withLock { $0[place].1.finish() }
    }
}

/// A view on an engine, followed until the trial ends. Its day is that of the pretend time, and `later` moves it on
/// for the view alone.
@MainActor
private final class Trial {
    let engine: EngineTrial
    let scanner: GateScanner
    let session: DiskSession
    let shown = Shown()
    let actions = PretendFileActions()
    /// What was said to VoiceOver.
    let announcer = PretendAnnouncer()
    let pauses = Pauses()
    private let dates = Dates()
    private var following: Task<Void, Never>?

    init(
        holding: [String] = [], isOnMains: Bool = true,
        changing: @Sendable (inout Mac) -> Void = { _ in }
    ) async throws {
        let time = PretendTime()
        let scanner = GateScanner(folders, holding: holding)
        self.scanner = scanner
        let change: @Sendable (inout Mac) -> Void = {
            $0.folders = scanner
            changing(&$0)
        }
        let engine = try await EngineTrial(
            time: time, onMains: { _ in isOnMains }, changing: change)
        self.engine = engine
        // The code folders are looked for as the app looks for them: when the engine runs.
        await engine.run(for: .seconds(1))
        session = DiskSession(
            AppEngine { engine.engine }, actions: actions, clock: { clock },
            date: { [dates] in time.now.date + dates.later },
            pause: { [pauses] in await pauses.wait($0) },
            announce: { [announcer] in announcer.announce($0) },
            show: { [shown] in shown.all.append($0) })
        follow()
        try await wait { shown.last != nil }
    }

    @MainActor private final class Dates { var later: TimeInterval = 0 }

    func pass(_ time: TimeInterval) { dates.later += time }

    func follow() {
        following = Task { [session] in await session.follow() }
    }

    func rest() async {
        following?.cancel()
        await following?.value
    }

    func wait(until isSo: () -> Bool) async throws {
        while !isSo() { try await Task.sleep(for: .milliseconds(5)) }
    }

    /// A click on `Rescan`, to the end of the scan and of what the view is told of it.
    func scan() async throws {
        session.take(.rescan)
        await session.settled()
        await engine.engine.settle()
        try await wait { shown.last?.isScanning == false && shown.last?.dependencies != nil }
    }

    var measured: Int { scanner.asked.count { $0 == path(.toolCaches) } }
}

/// The app goes on without a record: the view says what it can, each value that it has not read as `reading` (plan 12,
/// D14), and `Rescan` does nothing.
@MainActor
@Test(.timeLimit(.minutes(2)))
func withoutAnEngineTheViewSaysWhatItCan() async throws {
    let shown = Shown()
    let actions = PretendFileActions()
    let session = DiskSession(
        AppEngine { throw RecordError.inUse }, actions: actions, clock: { clock },
        show: { shown.all.append($0) })

    await session.follow()
    session.take(.rescan)
    session.take(.openSystemSettings)
    session.appBecameActive()
    await session.settled()

    let content = try #require(shown.last)
    #expect(content.header == "Not scanned yet")
    #expect(content.figure == nil && content.noFigure == "reading")
    #expect(content.places.count == KnownPlace.allCases.count)
    #expect(
        content.places.allSatisfy { $0.size.isEmpty && $0.fullPath.hasPrefix(NSHomeDirectory()) })
    #expect(content.dependencies == nil)
    #expect(shown.all.count == 1)
    #expect(actions.settingsOpened == 1)
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func rescanStartsAScanAndTheViewFollowsItToItsEnd() async throws {
    let trial = try await Trial(holding: [path(.docker)])
    defer { trial.scanner.open() }
    #expect(trial.shown.last?.header == "Not scanned yet")
    #expect(trial.shown.last?.figure?.number == "200 GB")

    trial.session.take(.rescan)
    try await trial.wait { trial.shown.last?.header == "Scanning, 2 of 7 places" }
    #expect(trial.shown.last?.places.first { $0.place == .docker }?.sign == .reading)

    trial.scanner.letGo(path(.docker))
    try await trial.wait { trial.shown.last?.header == "Scanned today 11:00" }
    #expect(trial.shown.last?.places.first?.size == "2 GB")
    #expect(trial.shown.last?.dependencies?.count == "4 in 4 projects")
    await trial.rest()
}

/// Plan 05, *Done when*: on battery no daily scan starts, and `Rescan` starts one.
@MainActor
@Test(.timeLimit(.minutes(2)))
func onABatteryNoneStartsByItselfAndTheButtonOfTheViewStartsOne() async throws {
    let trial = try await Trial(isOnMains: false)
    try await trial.scan()
    #expect(trial.measured == 1)

    trial.engine.time.pass(.seconds(2 * 86_400))
    await trial.engine.run(for: .seconds(600))
    #expect(trial.measured == 1)

    trial.session.take(.rescan)
    await trial.session.settled()
    await trial.engine.engine.settle()
    #expect(trial.measured == 2)
    await trial.rest()
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func nothingIsSaidTwiceAndAtMidnightTheWordsTurnOver() async throws {
    let trial = try await Trial()
    try await trial.scan()
    let told = trial.shown.all.count

    // Readings of the load, the same free space and the same day.
    await trial.engine.run(for: .seconds(120))
    try await Task.sleep(for: .milliseconds(50))
    #expect(trial.shown.all.count == told)

    trial.pass(86_400)
    await trial.engine.run(for: .seconds(60))
    try await trial.wait { trial.shown.last?.header == "Scanned yesterday 11:00" }
    await trial.rest()
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func aNewFreeSpaceIsSaidWithTheWordsOfItsDay() async throws {
    let free = Mutex(200_000_000_000)
    let trial = try await Trial(changing: {
        $0.disk = PretendReader {
            Disk(bytes: 500_000_000_000, freeBytes: free.withLock(\.self))
        }
    })
    try await trial.scan()

    trial.pass(86_400)
    free.withLock { $0 = 100_000_000_000 }
    await trial.engine.run(for: .seconds(60))
    try await trial.wait { trial.shown.last?.figure?.number == "100 GB" }
    #expect(trial.shown.last?.header == "Scanned yesterday 11:00")
    await trial.rest()
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func theStepsGoWhereTheyShould() async throws {
    let trial = try await Trial()
    try await trial.scan()
    let shuttle = path(.toolCaches)

    trial.session.take(.showInFinder(shuttle))
    #expect(trial.actions.shown == [shuttle])

    trial.session.take(.copyPath(shuttle))
    #expect(trial.actions.clipboard == shuttle)
    #expect(trial.shown.last?.places.first { $0.place == .toolCaches }?.isCopied == true)
    try await trial.wait { trial.pauses.durations.count == 1 }
    #expect(trial.pauses.durations == [.seconds(2)])
    trial.pauses.end(0)
    try await trial.wait { trial.shown.last?.places.contains { $0.isCopied } == false }

    trial.session.take(.sort(.untouched))
    #expect(trial.shown.last?.dependencies?.rows.first?.name == "loom-1")
    trial.session.take(.sort(.size))
    #expect(trial.shown.last?.dependencies?.rows.first?.name == "loom-4")
    #expect(trial.shown.last?.dependencies?.more == "Show 1 more")
    trial.session.take(.showMore)
    #expect(trial.shown.last?.dependencies?.rows.count == 4)
    await trial.rest()
}

/// A copy of another path, and the end of the first pause: the second mark stays.
@MainActor
@Test(.timeLimit(.minutes(2)))
func aSecondCopyHasItsOwnTwoSeconds() async throws {
    let trial = try await Trial()

    trial.session.take(.copyPath(path(.toolCaches)))
    try await trial.wait { trial.pauses.durations.count == 1 }
    trial.session.take(.copyPath(path(.appCaches)))
    try await trial.wait { trial.pauses.durations.count == 2 }
    trial.pauses.end(0)
    try await Task.sleep(for: .milliseconds(50))

    #expect(trial.shown.last?.places.first { $0.place == .appCaches }?.isCopied == true)
    trial.pauses.end(1)
    await trial.session.settled()
    #expect(trial.shown.last?.places.contains { $0.isCopied } == false)
    await trial.rest()
}

/// Plan 05, D14: after a press of `Open System Settings` at each return, for as long as a place is refused, also when
/// the view has been left meanwhile. The first return may come before the folder is allowed.
@MainActor
@Test(.timeLimit(.minutes(2)))
func afterAPressEachReturnReadsTheRefusedPlacesUntilNoneIsRefused() async throws {
    let trial = try await Trial()
    try await trial.scan()
    let refused = { trial.scanner.asked.count { $0 == path(.downloads) } }
    func comeBack() async {
        trial.session.appBecameActive()
        await trial.session.settled()
    }
    #expect(refused() == 1)

    await comeBack()
    #expect(refused() == 1)

    trial.session.take(.openSystemSettings)
    #expect(trial.actions.settingsOpened == 1)
    await trial.rest()
    trial.session.leave()
    await comeBack()
    #expect(refused() == 2)
    await comeBack()
    #expect(refused() == 3)

    trial.scanner.now(PretendFolderScanner([path(.downloads): used(1_000)]))
    await comeBack()
    #expect(refused() == 4)
    #expect(await trial.engine.engine.diskState.last?.places[.downloads]?.answer == used(1_000))
    await comeBack()
    #expect(refused() == 4)
}

/// A scan that runs at the return holds the question up until it is over. It is asked once, however often the app came
/// back meanwhile.
@MainActor
@Test(.timeLimit(.minutes(2)))
func aReturnInAScanReadsTheRefusedPlacesWhenTheScanIsOver() async throws {
    let trial = try await Trial(holding: [path(.docker)])
    defer { trial.scanner.open() }
    trial.scanner.letGo(path(.docker))
    try await trial.scan()
    let refused = { trial.scanner.asked.count { $0 == path(.downloads) } }
    #expect(refused() == 1)

    trial.session.take(.openSystemSettings)
    trial.session.take(.rescan)
    try await trial.wait { trial.shown.last?.isScanning == true }
    trial.session.appBecameActive()
    trial.session.appBecameActive()
    try await Task.sleep(for: .milliseconds(50))
    #expect(refused() == 1)

    trial.scanner.letGo(path(.docker))
    await trial.session.settled()
    await trial.engine.engine.settle()
    // Once by the scan, which reads it last, and once after it.
    #expect(refused() == 3)
    await trial.rest()
}

/// Quit in a scan that a return waits for: the scan is cut off, which is its end for whoever waits. Nothing is read
/// from then on, and no scan starts.
@MainActor
@Test(.timeLimit(.minutes(2)))
func aReturnThatWaitsForAScanReadsNothingWhenTheEngineEnds() async throws {
    let trial = try await Trial(holding: [path(.docker)])
    defer { trial.scanner.open() }
    trial.scanner.letGo(path(.docker))
    try await trial.scan()
    let engine = trial.engine.engine
    trial.session.take(.openSystemSettings)
    trial.session.take(.rescan)
    try await trial.wait { trial.shown.last?.isScanning == true }
    trial.session.appBecameActive()
    try await Task.sleep(for: .milliseconds(50))

    let running = Task { await engine.run() }
    running.cancel()
    await running.value
    await trial.session.settled()
    await engine.settle()
    let asked = trial.scanner.asked
    #expect(asked.count { $0 == path(.downloads) } == 1)

    // Nothing would hold up a scan that began now.
    trial.scanner.open()
    await engine.scan()
    await engine.readRefusedAgain()
    await engine.settle()
    #expect(await engine.diskState.progress == nil)
    #expect(trial.scanner.asked == asked)
    await trial.rest()
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func leftTheViewDropsTheLongListAndTheCopyAndKeepsTheSort() async throws {
    let trial = try await Trial()
    try await trial.scan()
    trial.session.take(.sort(.untouched))
    trial.session.take(.showMore)
    trial.session.take(.copyPath(path(.toolCaches)))

    await trial.rest()
    trial.session.leave()
    let told = trial.shown.all.count
    // Nothing is told of a view that is not seen.
    await trial.engine.run(for: .seconds(60))
    await trial.engine.engine.scan()
    await trial.engine.engine.settle()
    #expect(trial.shown.all.count == told)

    trial.follow()
    try await trial.wait { trial.shown.all.count > told }
    #expect(trial.shown.last?.dependencies?.sort == .untouched)
    #expect(trial.shown.last?.dependencies?.more == "Show 1 more")
    #expect(trial.shown.last?.places.contains { $0.isCopied } == false)
    await trial.rest()
}

/// Plan 14, D2: a path that was put on the clipboard is said, once for each press. `Show in Finder` says nothing.
@MainActor
@Test(.timeLimit(.minutes(2)))
func aCopiedPathIsSaidAndNothingElseThatIsPressed() async throws {
    let trial = try await Trial()
    try await trial.scan()
    let told = trial.announcer.said

    trial.session.take(.showInFinder(path(.toolCaches)))
    trial.session.take(.openSystemSettings)
    trial.session.take(.sort(.untouched))
    trial.session.take(.showMore)
    #expect(trial.announcer.said == told)

    trial.session.take(.copyPath(path(.toolCaches)))
    #expect(trial.announcer.said == told + ["Path copied"])
    trial.session.take(.copyPath(path(.toolCaches)))
    #expect(trial.announcer.said == told + ["Path copied", "Path copied"])
    await trial.rest()
}

/// Plan 14, D3: the end of a scan that `Rescan` started is said once, also when the view has been left meanwhile. A
/// second press while it runs started none.
@MainActor
@Test(.timeLimit(.minutes(2)))
func theEndOfAScanThatRescanStartedIsSaidOnce() async throws {
    let trial = try await Trial(holding: [path(.docker)])
    defer { trial.scanner.open() }

    trial.session.take(.rescan)
    try await trial.wait { trial.shown.last?.isScanning == true }
    trial.session.take(.rescan)
    await trial.rest()
    trial.session.leave()
    #expect(trial.announcer.said == [])

    trial.scanner.letGo(path(.docker))
    await trial.session.settled()
    #expect(trial.announcer.said == ["Scan finished"])
}

/// Plan 14, D3: the scan of the day ends in silence.
@MainActor
@Test(.timeLimit(.minutes(2)))
func theEndOfTheScanOfTheDayIsNotSaid() async throws {
    let trial = try await Trial()
    try await trial.scan()
    #expect(trial.announcer.said == ["Scan finished"])

    trial.engine.time.pass(.seconds(2 * 86_400))
    await trial.engine.run(for: .seconds(600))
    await trial.engine.engine.settle()

    #expect(trial.measured == 2)
    #expect(trial.announcer.said == ["Scan finished"])
    await trial.rest()
}

/// A `Rescan` while a scan runs that another began, as that of the day, started none: nothing is said for it.
@MainActor
@Test(.timeLimit(.minutes(2)))
func aRescanThatStartsNoScanSaysNothing() async throws {
    let trial = try await Trial(holding: [path(.docker)])
    defer { trial.scanner.open() }
    await trial.engine.engine.scan()

    trial.session.take(.rescan)
    await trial.session.settled()
    trial.scanner.letGo(path(.docker))
    await trial.engine.engine.settle()

    #expect(trial.announcer.said == [])
    await trial.rest()
}

/// A scan that is cut off because the app ends has not finished.
@MainActor
@Test(.timeLimit(.minutes(2)))
func aScanThatIsCutOffAsTheAppEndsIsNotSaid() async throws {
    let trial = try await Trial(holding: [path(.docker)])
    defer { trial.scanner.open() }
    let engine = trial.engine.engine
    trial.session.take(.rescan)
    try await trial.wait { trial.shown.last?.isScanning == true }

    let running = Task { await engine.run() }
    running.cancel()
    await running.value
    await trial.session.settled()

    #expect(trial.announcer.said == [])
    await trial.rest()
}
