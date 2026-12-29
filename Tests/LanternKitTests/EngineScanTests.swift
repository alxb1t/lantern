import Darwin
import Foundation
import LanternPretend
import Synchronization
import Testing

@testable import LanternKit

private let code = "\(Mac.pretendHome)/Developer"

private func path(_ place: KnownPlace) -> String { place.path(in: Mac.pretendHome) }

private func used(_ bytes: Int) -> FolderAnswer {
    .read(FolderUse(bytes: bytes, lastUsed: Date(second: 1_798_000_000)))
}

private let shuttle = DependencyProject(
    path: "\(code)/shuttle", folders: 2, bytes: 5_000, lastTouched: Date(second: 1_790_000_000))

/// A Mac with a few of the known places and a code folder with a project.
private let pretend = PretendFolderScanner(
    [
        path(.toolCaches): used(100), path(.appCaches): used(900), path(.docker): .notAllowed,
        path(.ollamaModels): used(0), path(.npmCache): used(500),
        code: used(0),
    ], projects: [code: [shuttle]])

private func trial(
    _ scanner: any FolderScanner, in folder: TemporaryFolder? = nil,
    time: PretendTime = PretendTime(),
    onMains: @escaping @Sendable (Duration) -> Bool = { _ in true }
) async throws -> EngineTrial {
    try await EngineTrial(
        in: folder, time: time, onMains: onMains, changing: { $0.folders = scanner })
}

extension EngineTrial {
    /// A scan, to its end.
    fileprivate func scan() async {
        await engine.scan()
        await engine.settle()
    }

    fileprivate var last: DiskScan? {
        get async { await engine.diskState.last }
    }

    fileprivate var progress: ScanProgress? {
        get async { await engine.diskState.progress }
    }
}

@Test func aScanMeasuresThePlacesAndFindsTheProjects() async throws {
    let trial = try await trial(pretend)

    await trial.scan()

    let start = trial.time.now.date
    let last = try #require(await trial.last)
    #expect(last.start == start && last.end == start)
    #expect(last.places.count == KnownPlace.allCases.count)
    #expect(last.places[.appCaches] == PlaceReading(used(900), date: start))
    #expect(last.places[.docker]?.answer == .notAllowed)
    #expect(last.places[.downloads]?.answer == .notFound)
    #expect(last.projects == [shuttle])
    #expect(await trial.progress == nil)
}

@Test(.timeLimit(.minutes(2)))
func theFirstScanReadsThePlacesInTheirOrderAndTellsEachStep() async throws {
    let scanner = GateScanner(pretend, holding: [path(.docker), code])
    defer { scanner.open() }
    let trial = try await trial(scanner)
    let changes = await trial.engine.changes()

    await trial.engine.scan()
    // At once: it says that it scans.
    let first = try #require(await trial.progress)
    #expect(first.order == KnownPlace.allCases)
    #expect(first.reading == .toolCaches && first.read.isEmpty)

    #expect(await scanner.arrival() == path(.docker))
    // The two places before it are told of.
    var told = changes.makeAsyncIterator()
    for _ in 0..<3 { #expect(await told.next() == .scan) }
    let third = try #require(await trial.progress)
    #expect(third.reading == .docker)
    #expect(third.read.keys.sorted { $0.name < $1.name } == [.appCaches, .toolCaches])
    #expect(third.read[.toolCaches]?.answer == used(100))
    #expect(await trial.last == nil)

    scanner.letGo(path(.docker))
    #expect(await scanner.arrival() == code)
    // The other five, and then the code folders.
    for _ in 0..<5 { #expect(await told.next() == .scan) }
    let fourth = try #require(await trial.progress)
    #expect(fourth.reading == nil && fourth.read.count == 7)

    scanner.letGo(code)
    await trial.engine.settle()
    #expect(await told.next() == .scan)
    #expect(await trial.progress == nil)
    #expect(await trial.last?.projects == [shuttle])
    #expect(scanner.asked == KnownPlace.allCases.map(path) + [code])
}

@Test(.timeLimit(.minutes(2)))
func aSecondClickWhileItScansDoesNothing() async throws {
    let scanner = GateScanner(pretend, holding: [path(.toolCaches)])
    defer { scanner.open() }
    let trial = try await trial(scanner)

    await trial.engine.scan()
    _ = await scanner.arrival()
    await trial.engine.scan()
    scanner.letGo(path(.toolCaches))
    await trial.engine.settle()

    #expect(scanner.asked.count { $0 == path(.toolCaches) } == 1)
}

/// The view shows them in this order, so this is the order in which they change.
@Test func aLaterScanReadsTheBiggestOfTheLastOneFirst() async throws {
    let scanner = GateScanner(pretend)
    let trial = try await trial(scanner)
    await trial.scan()
    let before = scanner.asked.count

    await trial.engine.scan()

    // By size, then those with nothing in them, then what is not there, and what is refused last.
    let order: [KnownPlace] = [
        .appCaches, .npmCache, .toolCaches, .ollamaModels, .downloads, .goModules, .docker,
    ]
    #expect(await trial.progress?.order == order)
    await trial.engine.settle()
    #expect(Array(scanner.asked.dropFirst(before)) == order.map(path) + [code])
}

@Test func theLastScanIsThereAfterANewStart() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    let first: DiskScan
    do {
        let trial = try await trial(pretend, in: folder, time: time)
        await trial.scan()
        first = try #require(await trial.last)
    }

    let second = try await trial(PretendFolderScanner(), in: folder, time: time)

    #expect(await second.last == first)
}

@Test func aCodeFolderInsideAnotherIsNotReadTwice() async throws {
    let folder = try TemporaryFolder()
    let outer = "\(Mac.pretendHome)/Code"
    let folders = [code, outer, "\(outer)/inner", outer, "\(outer)-old"]
    try SettingsStore(folder: folder.url).change { $0.codeFolders = folders }
    let scanner = GateScanner(pretend)
    let trial = try await trial(scanner, in: folder)

    await trial.scan()

    #expect(Array(scanner.asked.dropFirst(7)) == [code, outer, "\(outer)-old"])
}

/// The record has as many pages as it needs for itself, and no more.
@Test func aScanThatCannotBeWrittenIsShownAndSaid() async throws {
    let many = (0..<500).map {
        DependencyProject(path: "\(code)/loom-\($0)", folders: 1, bytes: 1, lastTouched: nil)
    }
    let scanner = PretendFolderScanner([code: used(0)], projects: [code: many])
    let trial = try await EngineTrial(mostPages: 16, changing: { $0.folders = scanner })
    let changes = await trial.engine.changes()

    await trial.engine.scan()
    await trial.engine.settle()

    #expect(await trial.last?.projects.count == 500)
    let told = await changes.untilNow()
    #expect(
        told.contains {
            if case .notRecorded = $0 { true } else { false }
        })
}

/// A pretend Mac on which an error cuts off the walk through these folders: nobody has said to stop.
private struct CutOffScanner: FolderScanner {
    let cut: Set<String>

    func measure(_ path: String, goesOn: () -> Bool) -> FolderAnswer? {
        cut.contains(path) ? nil : pretend.measure(path, goesOn: goesOn)
    }

    func projects(in codeFolder: String, goesOn: () -> Bool) -> [DependencyProject]? {
        cut.contains(codeFolder) ? nil : pretend.projects(in: codeFolder, goesOn: goesOn)
    }

    func isFolder(_ path: String) -> Bool { pretend.isFolder(path) }
}

@Test func aPlaceWhoseWalkAnErrorCutsOffIsNotAllowedAndTheScanGoesOn() async throws {
    let trial = try await trial(CutOffScanner(cut: [path(.appCaches)]))

    await trial.scan()

    let last = try #require(await trial.last)
    #expect(last.places[.appCaches]?.answer == .notAllowed)
    #expect(last.places[.npmCache]?.answer == used(500))
    #expect(last.projects == [shuttle])
}

/// The projects of a search that was cut off are not all of them: they are not to take the place of the last ones.
@Test func aSearchThatIsCutOffLeavesTheLastScanAndTheNextBeginsAnew() async throws {
    let scanner = GateScanner(pretend)
    let trial = try await trial(scanner)
    await trial.scan()
    let first = try #require(await trial.last)

    scanner.now(CutOffScanner(cut: [code]))
    trial.time.pass(.seconds(100))
    await trial.scan()

    #expect(await trial.progress == nil)
    #expect(await trial.last == first)
    // All places again, from the first one on: nothing is kept of the scan that was cut off.
    let order = DiskContent.order(last: first, progress: nil)
    let before = scanner.asked.count
    scanner.now(pretend)
    await trial.scan()
    #expect(Array(scanner.asked.dropFirst(before)) == order.map(path) + [code])
    #expect(await trial.last?.start == trial.time.now.date)
}

/// Notes the priority of the thread on which it is asked.
private final class PriorityScanner: FolderScanner {
    private let notes = Mutex<[Int32]>([])

    var priorities: [Int32] { notes.withLock(\.self) }

    private func note() {
        let priority = getpriority(PRIO_DARWIN_THREAD, 0)
        notes.withLock { $0.append(priority) }
    }

    func measure(_ path: String, goesOn: () -> Bool) -> FolderAnswer? {
        note()
        return pretend.measure(path, goesOn: goesOn)
    }

    func projects(in codeFolder: String, goesOn: () -> Bool) -> [DependencyProject]? {
        note()
        return pretend.projects(in: codeFolder, goesOn: goesOn)
    }

    func isFolder(_ path: String) -> Bool { pretend.isFolder(path) }
}

@Test func theScanOfTheEngineRunsAtTheLowestPriority() async throws {
    let scanner = PriorityScanner()
    let trial = try await trial(scanner)

    await trial.scan()

    #expect(scanner.priorities == Array(repeating: 1, count: 8))
}

// A scan that is cut off, and what goes on beside one.

/// Ends the engine, or lets it run for so long, while a scan stands: the pretend time does not wait for the scan then.
extension EngineTrial {
    fileprivate func runBesideTheScan(for duration: Duration) async {
        time.beforeEachWait {}
        await run(for: duration)
    }
}

/// A daily scan starts on mains only, and one that runs when the power goes is finished.
@Test(.timeLimit(.minutes(2)))
func aScanThatRunsWhenThePowerGoesIsFinished() async throws {
    let time = PretendTime()
    let day = Duration.seconds(86_400)
    let scanner = GateScanner(pretend, holding: [path(.docker)])
    defer { scanner.open() }
    // The plug is pulled ten minutes after the daily scan is due.
    let trial = try await trial(scanner, time: time, onMains: { $0 < day + .seconds(600) })
    scanner.letGo(path(.docker))
    await trial.scan()
    _ = await scanner.arrival()
    time.pass(day)
    let engine = trial.engine
    time.beforeEachWait { [weak engine] in
        guard time.now.elapsed > day + .seconds(900) else { return }
        scanner.letGo(path(.docker))
        await engine?.settle()
    }

    await trial.run(for: .seconds(1_200))

    let last = try #require(await trial.last)
    #expect(last.start.timeIntervalSince(PretendTime().now.date) >= 86_400)
    #expect(last.end.timeIntervalSince(last.start) > 600)
    #expect(scanner.cut == [])
}

@Test(.timeLimit(.minutes(2)))
func aScanCutOffInItsThirdPlaceLeavesTheLastOne() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    // The third place of the second scan.
    let third = path(.toolCaches)
    let scanner = GateScanner(pretend, holding: [third])
    defer { scanner.open() }
    let first: DiskScan
    do {
        let trial = try await trial(scanner, in: folder, time: time)
        scanner.letGo(third)
        await trial.scan()
        _ = await scanner.arrival()
        first = try #require(await trial.last)

        time.pass(.seconds(100))
        await trial.engine.scan()
        #expect(await scanner.arrival() == third)
        #expect(await trial.progress?.order.firstIndex(of: .toolCaches) == 2)
        let changes = await trial.engine.changes()
        await trial.runBesideTheScan(for: .seconds(1))

        #expect(await trial.progress == nil)
        #expect(await trial.last == first)
        #expect(await changes.untilNow().contains(.scan))
    }

    let after = try await trial(PretendFolderScanner(), in: folder, time: time)
    #expect(await after.last == first)
}

/// macOS asks the user about a folder, and the thread stands until they answer.
@Test(.timeLimit(.minutes(2)))
func theEngineEndsAtOnceWhenTheScanHangs() async throws {
    let scanner = GateScanner(pretend, holding: [path(.docker)], isDeaf: true)
    defer { scanner.open() }
    let trial = try await trial(scanner)
    await trial.engine.scan()
    _ = await scanner.arrival()

    await trial.runBesideTheScan(for: .seconds(1))

    #expect(await trial.progress == nil)
    #expect(await trial.last == nil)
}

@Test(.timeLimit(.minutes(2)))
func aScanHoldsUpNoRow() async throws {
    let scanner = GateScanner(pretend, holding: [path(.toolCaches)], isDeaf: true)
    defer { scanner.open() }
    let trial = try await trial(scanner)
    await trial.engine.scan()
    _ = await scanner.arrival()

    await trial.runBesideTheScan(for: .seconds(600))

    #expect(try await trial.minutes().count == 10)
    #expect(await trial.engine.health != Health())
    #expect(await trial.engine.services != nil)
}

/// After a sleep of the Mac all else begins anew. The scan goes on where it was.
@Test(.timeLimit(.minutes(2)))
func aScanGoesOnAfterASleep() async throws {
    let time = PretendTime(asleep: [.seconds(100) ..< .seconds(900)])
    let scanner = GateScanner(pretend, holding: [path(.docker)])
    defer { scanner.open() }
    let trial = try await trial(scanner, time: time)
    await trial.engine.scan()
    _ = await scanner.arrival()
    let engine = trial.engine
    time.beforeEachWait { [weak engine] in
        guard time.now.elapsed > .seconds(900) else { return }
        scanner.letGo(path(.docker))
        await engine?.settle()
    }

    await trial.run(for: .seconds(1_200))

    let last = try #require(await trial.last)
    #expect(last.places.count == 7)
    #expect(last.end.timeIntervalSince(last.start) > 800)
    #expect(scanner.cut == [])
}
