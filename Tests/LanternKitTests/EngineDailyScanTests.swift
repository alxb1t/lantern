import Foundation
import LanternPretend
import Testing

@testable import LanternKit

private let day = 86_400.0

/// An engine on a Mac with a scanner that notes what it was asked for.
private struct Trial {
    let time = PretendTime()
    let scanner = GateScanner(PretendFolderScanner())
    let folder: TemporaryFolder

    init() throws {
        folder = try TemporaryFolder()
    }

    func engine(
        onMains: @escaping @Sendable (Duration) -> Bool = { _ in true }, mostPages: Int? = nil
    ) async throws -> EngineTrial {
        try await EngineTrial(
            in: folder, time: time, onMains: onMains, mostPages: mostPages,
            changing: { $0.folders = scanner })
    }

    /// How many scans have begun.
    var scans: Int {
        scanner.asked.count { $0 == KnownPlace.toolCaches.path(in: Mac.pretendHome) }
    }
}

/// Moves the clocks without the engine, to a little before the time since the start of the trial.
extension EngineTrial {
    fileprivate func skip(to seconds: Double) {
        time.pass(.seconds(seconds) - time.now.elapsed)
    }

    fileprivate func clickRescan() async {
        await engine.scan()
        await engine.settle()
    }
}

@Test func noScanStartsByItselfBeforeTheFirst() async throws {
    let trial = try Trial()
    let engine = try await trial.engine()

    await engine.run(for: .seconds(600))
    engine.skip(to: 3 * day)
    await engine.run(for: .seconds(600))

    #expect(trial.scans == 0)
}

@Test func aScanIsDueADayAfterTheStartOfTheLastOne() async throws {
    let trial = try Trial()
    let engine = try await trial.engine()
    await engine.clickRescan()

    engine.skip(to: day - 600)
    await engine.run(for: .seconds(540))
    #expect(trial.scans == 1)

    await engine.run(for: .seconds(120))
    #expect(trial.scans == 2)
    #expect(
        await engine.engine.diskState.last?.start == trial.time.now.date - (60 as TimeInterval))
}

@Test func theDailyScanIsDueAlsoAfterANewStart() async throws {
    let trial = try Trial()
    do {
        let first = try await trial.engine()
        await first.clickRescan()
    }
    trial.time.pass(.seconds(day))
    let second = try await trial.engine()

    await second.run(for: .seconds(60))

    #expect(trial.scans == 2)
}

@Test func onBatteryNoDailyScanStartsAndRescanStartsOne() async throws {
    let trial = try Trial()
    // The plug goes in two days later.
    let engine = try await trial.engine(onMains: { $0 > .seconds(2 * day) })
    await engine.clickRescan()
    #expect(trial.scans == 1)

    engine.skip(to: day + 600)
    await engine.run(for: .seconds(1_800))
    #expect(trial.scans == 1)
    await engine.clickRescan()
    #expect(trial.scans == 2)

    // On mains again, and a day after the last one: at the next row.
    engine.skip(to: 3 * day)
    await engine.run(for: .seconds(600))
    #expect(trial.scans == 3)
}

/// Somebody set the clock back.
@Test func aScanThatStartedInTheFutureIsDue() async throws {
    let trial = try Trial()
    let engine = try await trial.engine()
    await engine.clickRescan()

    trial.time.setClock(by: -3_600)
    await engine.run(for: .seconds(60))

    #expect(trial.scans == 2)
}

/// The clock on the wall says what is due, but whoever sets it starts no scan after scan.
@Test func twoDailyScansBeginADayApartAtTheLeast() async throws {
    let trial = try Trial()
    let engine = try await trial.engine()
    await engine.clickRescan()
    trial.time.setClock(by: -3_600)
    await engine.run(for: .seconds(60))
    #expect(trial.scans == 2)

    trial.time.setClock(by: -3_600)
    await engine.run(for: .seconds(600))
    trial.time.setClock(by: 2 * day)
    await engine.run(for: .seconds(600))

    #expect(trial.scans == 2)
}

@Test func aDailyScanThatCannotBeWrittenDoesNotBeginAgainAtEachRow() async throws {
    let trial = try Trial()
    let code = "\(Mac.pretendHome)/Developer"
    try SettingsStore(folder: trial.folder.url).change { $0.codeFolders = [code] }
    do {
        let first = try await trial.engine()
        await first.clickRescan()
    }
    trial.time.pass(.seconds(day))
    // The record has no room for anything new, and this scan finds much more than the first.
    let many = (0..<500).map {
        DependencyProject(path: "\(code)/loom-\($0)", folders: 1, bytes: 1, lastTouched: nil)
    }
    let scanner = GateScanner(PretendFolderScanner(projects: [code: many]))
    do {
        let second = try await EngineTrial(
            in: trial.folder, time: trial.time, mostPages: 1,
            changing: { $0.folders = scanner })

        await second.run(for: .seconds(1_800))

        #expect(scanner.asked.count { $0 == code } == 1)
        #expect(await second.engine.diskState.last?.projects.count == 500)
    }
    // It was not written.
    try await trial.folder.engineIsGone()
    #expect(try Record(folder: trial.folder.url).lastScan()?.projects == [])
}
