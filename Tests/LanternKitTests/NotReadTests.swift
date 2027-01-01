import Foundation
import LanternPretend
import Synchronization
import Testing

@testable import LanternKit

// A walk that an error cut off has words of its own, and no offer of System Settings (plan 12, D12).

private let home = Mac.pretendHome
private let code = "\(home)/Developer"
private let looms = "\(home)/Looms"
private let downloads = "\(home)/Downloads"
private let line = "Lantern could not read this folder to its end."

private func use(_ bytes: Int) -> FolderAnswer {
    .read(FolderUse(bytes: bytes, lastUsed: Date(timeIntervalSince1970: 1_700_000_000)))
}

private func project(_ path: String) -> DependencyProject {
    DependencyProject(path: path, folders: 1, bytes: 5_000, lastTouched: nil)
}

/// A Mac on which an error cuts off the walk through the Downloads and through the code folder `Looms`. The app caches
/// are refused, and it counts what is measured.
private final class CutOff: FolderScanner {
    private let measured = Mutex<[String]>([])
    private let inner = PretendFolderScanner(
        [
            KnownPlace.appCaches.path(in: Mac.pretendHome): .notAllowed,
            KnownPlace.npmCache.path(in: Mac.pretendHome): use(500), downloads: use(9_000),
            code: use(1), looms: use(1),
        ],
        projects: [code: [project("\(code)/shuttle")], looms: [project("\(looms)/treadle")]])

    var asked: [String] { measured.withLock(\.self) }

    func measure(_ path: String, goesOn: () -> Bool) -> FolderAnswer? {
        measured.withLock { $0.append(path) }
        return path == downloads ? nil : inner.measure(path, goesOn: goesOn)
    }

    func projects(in codeFolder: String, goesOn: () -> Bool) -> [DependencyProject]? {
        codeFolder == looms ? nil : inner.projects(in: codeFolder, goesOn: goesOn)
    }

    func isFolder(_ path: String) -> Bool { inner.isFolder(path) }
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

private func trial(
    in folder: TemporaryFolder, _ time: PretendTime, _ scanner: CutOff
) async throws -> EngineTrial {
    try await EngineTrial(in: folder, time: time, changing: { $0.folders = scanner })
}

private func expectTheRowOfAPlaceThatWasNotRead(_ content: DiskContent) throws {
    let row = try #require(content.places.first { $0.place == .downloads })
    #expect(row.size == "not read")
    #expect(row.note == line)
    #expect(row.used == "")
    #expect(row.isSoft)
    #expect(!row.isNameSoft)
    #expect(row.sign == .none)
    #expect(!row.hasButtons)
    #expect(!row.offersSettings)
    #expect(row.spoken == "Downloads, ~/Downloads, not read")
    #expect(content.step(for: .place(.downloads), on: .finder) == nil)
}

@Test func aPlaceThatWasCutOffReadsNotReadAndAPlaceThatIsRefusedReadsAsBefore() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    do {
        let first = try await trial(in: folder, time, CutOff())
        // It reads the disk, which the panel is drawn from.
        await first.run(for: .seconds(1))

        await first.scanAll()

        let content = await first.disk
        try expectTheRowOfAPlaceThatWasNotRead(content)
        let refused = try #require(content.places.last)
        #expect(refused.place == .appCaches)
        #expect(refused.size == "not allowed")
        #expect(refused.sign == .locked)
        #expect(refused.offersSettings)
        #expect(refused.note == nil)
        #expect(content.notAllowedLine?.hasPrefix("macOS has not let Lantern") == true)
        // It has no size of its own: what it takes is in everything else.
        #expect(content.panel?.parts.map(\.place) == [.npmCache])
    }

    // The record has it.
    let second = try await trial(in: folder, time, CutOff())

    try expectTheRowOfAPlaceThatWasNotRead(await second.disk)
}

@Test func aCodeFolderThatWasCutOffHasARowWithTheSameWords() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    do {
        let first = try await trial(in: folder, time, CutOff())
        try await first.engine.add(codeFolders: [looms])

        await first.scanAll()

        let list = try #require(await first.disk.dependencies)
        #expect(list.rows.map(\.name) == ["shuttle"])
        #expect(list.cutOff.map(\.path) == [looms])
        #expect(list.cutOff.map(\.spoken) == ["~/Looms, not read"])
        #expect(list.unread == nil)
        #expect(await first.disk.projectStops == [.project("\(code)/shuttle"), .project(looms)])
    }

    let second = try await trial(in: folder, time, CutOff())

    #expect(await second.disk.dependencies?.cutOff.map(\.name) == ["~/Looms"])

    try await second.engine.remove(codeFolder: looms)

    #expect(await second.disk.dependencies?.cutOff == [])
    #expect(await second.engine.diskState.last?.foldersCutOff == [])
}

/// Its removal was made without an engine, or the record could not take it: nobody has tried it since it was added
/// again.
@Test func aCutOffFolderThatIsNoLongerListedDoesNotStayInTheKeptScan() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    do {
        let first = try await trial(in: folder, time, CutOff())
        try await first.engine.add(codeFolders: [looms])
        await first.scanAll()
    }
    try SettingsStore(folder: folder.url).change { $0.remove(codeFolder: looms) }

    let second = try await trial(in: folder, time, CutOff())

    #expect(await second.engine.diskState.last?.foldersCutOff == [])
}

/// With no project to show, the list must not say that none was found.
@Test func withEveryCodeFolderCutOffTheListHasTheirRowsAndNoOtherWord() async throws {
    let first = try await trial(in: try TemporaryFolder(), PretendTime(), CutOff())
    try await first.engine.remove(codeFolder: code)
    try await first.engine.add(codeFolders: [looms])

    await first.scanAll()

    let list = try #require(await first.disk.dependencies)
    #expect(list.message == nil)
    #expect(list.count == nil)
    #expect(list.cutOff.map(\.name) == ["~/Looms"])
}

/// After `Open System Settings` the refused places are read once more: one that was cut off is not among them.
@Test func aPlaceThatWasCutOffIsNotReadOnceMoreWithTheRefusedOnes() async throws {
    let scanner = CutOff()
    let first = try await trial(in: try TemporaryFolder(), PretendTime(), scanner)
    await first.scanAll()
    let before = scanner.asked.count

    await first.engine.readRefusedAgain()

    #expect(Array(scanner.asked.dropFirst(before)) == [KnownPlace.appCaches.path(in: home)])
}

/// A scan that an older Lantern has kept has no list of the folders that were cut off.
@Test func aScanWithoutFoldersThatWereCutOffIsStillRead() throws {
    let folder = try TemporaryFolder()
    let record = try Record(folder: folder.url)
    try record.keep(
        DiskScan(
            start: Date(second: 1), end: Date(second: 2), places: [:], projects: [],
            foldersCutOff: [looms]))
    #expect(try record.lastScan()?.foldersCutOff == [looms])
    try record.database.run("UPDATE scan SET found = json_remove(found, '$.foldersCutOff')")

    #expect(try record.lastScan()?.foldersCutOff == [])
}

@Test func theLineOfAScanNamesAPlaceThatWasNotRead() {
    let scan = DiskScan(
        start: Date(second: 0), end: Date(second: 1),
        places: [.downloads: PlaceReading(.notRead, date: Date(second: 1))], projects: [])

    #expect(scan.line(timeZone: .gmt).contains("Downloads not read"))
}
