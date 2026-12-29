import Foundation
import LanternPretend
import Testing

@testable import LanternKit

private let home = Mac.pretendHome
private let code = "\(home)/Developer"
private let looms = "\(home)/Looms"

private func project(_ path: String) -> DependencyProject {
    DependencyProject(path: path, folders: 1, bytes: 5_000, lastTouched: nil)
}

/// Two code folders with a project in each. The first is a usual one: it is found by itself.
private let pretend = PretendFolderScanner(
    [code: .read(FolderUse(bytes: 0, lastUsed: nil))],
    projects: [
        code: [project("\(code)/shuttle")], looms: [project("\(looms)/treadle")],
    ])

private func trial(_ scanner: any FolderScanner = pretend) async throws -> EngineTrial {
    try await EngineTrial(changing: { $0.folders = scanner })
}

extension EngineTrial {
    fileprivate func scanNow() async {
        await engine.scan()
        await engine.settle()
    }

    fileprivate var names: [String] {
        get async { await engine.diskState.last?.projects.map(\.name).sorted() ?? [] }
    }

    /// What Disk says of its dependency folders.
    fileprivate var dependencies: DiskContent.Dependencies? {
        get async {
            DiskContent(await engine.diskState, now: time.now.date, home: Mac.pretendHome)
                .dependencies
        }
    }
}

@Test func aFolderAddedShowsInDiskAfterTheNextScanAndUntilThenDiskSaysSo() async throws {
    let trial = try await trial()
    await trial.scanNow()
    #expect(await trial.dependencies?.unread == nil)

    try await trial.engine.add(codeFolders: ["\(looms)/"])

    #expect(await trial.names == ["shuttle"])
    #expect(await trial.dependencies?.unread == "~/Looms is not read yet. Rescan reads it now.")

    await trial.scanNow()

    #expect(await trial.names == ["shuttle", "treadle"])
    #expect(await trial.dependencies?.unread == nil)
}

@Test func theFoldersHaveNoSlashAtTheEndAndNoneIsThereTwiceAndTheyKeepTheirOrder() async throws {
    let trial = try await trial()

    try await trial.engine.add(codeFolders: ["\(looms)/", "\(home)/Bobbins", looms])
    try await trial.engine.add(codeFolders: ["\(code)/"])

    #expect(trial.engine.settings.now.codeFolders == [code, looms, "\(home)/Bobbins"])
}

@Test func theLineCountsTheFoldersThatAreNotRead() async throws {
    let trial = try await trial()
    // Before the first scan there is no list of dependency folders to say it in.
    #expect(await trial.dependencies == nil)
    await trial.scanNow()

    try await trial.engine.add(codeFolders: [looms, "\(home)/Bobbins"])

    #expect(
        await trial.dependencies?.unread
            == "2 code folders are not read yet. Rescan reads them now.")
}

@Test func aFolderInOneThatWasReadIsReadWithIt() async throws {
    let trial = try await trial()
    await trial.scanNow()

    try await trial.engine.add(codeFolders: ["\(code)/threads"])

    #expect(await trial.dependencies?.unread == nil)
}

@Test func nothingIsSaidOfItWhileAScanRuns() async throws {
    let date = Date(second: 1_798_000_000)
    let state = DiskState(
        codeFolders: [looms],
        last: DiskScan(start: date, end: date, places: [:], projects: [], codeFolders: []),
        progress: ScanProgress(order: KnownPlace.allCases))

    #expect(DiskContent(state, now: date, home: home).dependencies?.unread == nil)
}

@Test func ofAScanOfAnOlderLanternNothingIsSaid() async throws {
    let date = Date(second: 1_798_000_000)
    let state = DiskState(
        codeFolders: [looms],
        last: DiskScan(start: date, end: date, places: [:], projects: []))

    #expect(DiskContent(state, now: date, home: home).dependencies?.unread == nil)
}
