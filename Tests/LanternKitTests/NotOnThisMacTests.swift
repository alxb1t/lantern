import Darwin
import Foundation
import LanternPretend
import Testing

@testable import LanternKit

private let home = Mac.pretendHome
private let code = "\(home)/Developer"
private let looms = "\(home)/Looms"
private let downloads = "\(home)/Downloads"

private func empty() -> FolderAnswer { .read(FolderUse(bytes: 0, lastUsed: nil)) }

private func project(_ path: String) -> DependencyProject {
    DependencyProject(path: path, folders: 1, bytes: 5_000, lastTouched: nil)
}

/// A code folder and a known place that lie elsewhere, as in a cloud folder that is not downloaded.
private let away = PretendFolderScanner(
    [code: empty(), downloads: .notOnThisMac, looms: .notOnThisMac],
    projects: [code: [project("\(code)/shuttle")], looms: [project("\(looms)/treadle")]])

private func trial(
    in folder: TemporaryFolder, _ time: PretendTime, _ scanner: any FolderScanner = away
) async throws -> EngineTrial {
    try await EngineTrial(in: folder, time: time, changing: { $0.folders = scanner })
}

extension EngineTrial {
    fileprivate func scanAll() async {
        await engine.scan()
        await engine.settle()
    }

    fileprivate var disk: DiskContent {
        get async {
            DiskContent(await engine.diskState, now: time.now.date, home: Mac.pretendHome)
        }
    }
}

/// As a place that is not found: no size, no age, and nothing to press.
private func expectTheRowOfAPlaceElsewhere(_ content: DiskContent) throws {
    let row = try #require(content.places.first { $0.place == .downloads })
    #expect(row.size == "not on this Mac")
    #expect(row.isElsewhere)
    #expect(row.used == "")
    #expect(row.isSoft)
    #expect(row.isNameSoft)
    #expect(!row.hasButtons)
    #expect(!row.offersSettings)
    #expect(row.sign == .none)
    #expect(row.spoken == "Downloads, ~/Downloads, not on this Mac")
}

@Test func aFolderThatIsNotOnThisMacHasARowInDiskWhichSaysSo() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    do {
        let first = try await trial(in: folder, time)
        try await first.engine.add(codeFolders: [looms])

        await first.scanAll()

        let content = await first.disk
        try expectTheRowOfAPlaceElsewhere(content)
        let list = try #require(content.dependencies)
        #expect(list.rows.map(\.name) == ["shuttle"])
        #expect(list.elsewhere.map(\.path) == [looms])
        #expect(list.elsewhere.map(\.name) == ["~/Looms"])
        #expect(list.elsewhere.map(\.spoken) == ["~/Looms, not on this Mac"])
        // It has its row, and no sentence that it is still to be read.
        #expect(list.unread == nil)
        #expect(await first.engine.diskState.last?.codeFolders == [code])
        #expect(content.projectStops == [.project("\(code)/shuttle"), .project(looms)])
        #expect(content.step(for: .project(looms), on: .finder) == nil)
    }

    // The record has it.
    let second = try await trial(in: folder, time)

    try expectTheRowOfAPlaceElsewhere(await second.disk)
    #expect(await second.disk.dependencies?.elsewhere.map(\.name) == ["~/Looms"])

    try await second.engine.remove(codeFolder: looms)

    #expect(await second.disk.dependencies?.elsewhere == [])
    #expect(await second.engine.diskState.last?.foldersElsewhere == [])
}

/// With no project to show, the list must not say that none was found: those folders were not looked into.
@Test func withEveryCodeFolderElsewhereTheListHasTheirRowsAndNoOtherWord() async throws {
    let folder = try TemporaryFolder()
    let first = try await trial(
        in: folder, PretendTime(), PretendFolderScanner([looms: .notOnThisMac]))
    try await first.engine.add(codeFolders: [looms])

    await first.scanAll()

    let list = try #require(await first.disk.dependencies)
    #expect(list.message == nil)
    #expect(list.count == nil)
    #expect(!list.offersSettings)
    #expect(list.elsewhere.map(\.name) == ["~/Looms"])
}

@Test(.timeLimit(.minutes(2)))
func theRowsStayWhileAScanRunsAndAPlaceIsAnewAsItIsRead() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    do {
        let first = try await trial(in: folder, time)
        try await first.engine.add(codeFolders: [looms])
        await first.scanAll()
    }
    // It holds the second scan at a code folder, after all the places.
    let held = GateScanner(away, holding: [code])
    defer { held.open() }
    let second = try await trial(in: folder, time, held)

    let changes = await second.engine.changes()

    await second.engine.scan()
    _ = await held.arrival()
    // Its thread stands at the code folder. What it has said of the places may still be on its way to the engine.
    var told = changes.makeAsyncIterator()
    for _ in 0...KnownPlace.allCases.count { #expect(await told.next() == .scan) }

    let content = await second.disk
    #expect(content.isScanning)
    #expect(content.dependencies?.elsewhere.map(\.name) == ["~/Looms"])
    let row = try #require(content.places.first { $0.place == .downloads })
    #expect(row.size == "not on this Mac")
    #expect(row.sign == .read)
    held.letGo(code)
    await second.engine.settle()
}

/// A scan that an older Lantern has kept has no list of the folders elsewhere.
@Test func aScanOfAnOlderLanternIsStillRead() throws {
    let folder = try TemporaryFolder()
    let record = try Record(folder: folder.url)
    try record.keep(
        DiskScan(
            start: Date(second: 1), end: Date(second: 2), places: [:], projects: [],
            foldersElsewhere: [looms]))
    try record.database.run("UPDATE scan SET found = json_remove(found, '$.foldersElsewhere')")

    #expect(try record.lastScan()?.foldersElsewhere == [])
}

@Test func theLineOfAScanNamesAPlaceThatIsElsewhere() {
    let scan = DiskScan(
        start: Date(second: 0), end: Date(second: 1),
        places: [.downloads: PlaceReading(.notOnThisMac, date: Date(second: 1))], projects: [])

    #expect(scan.line(timeZone: .gmt).contains("Downloads not on this Mac"))
}
