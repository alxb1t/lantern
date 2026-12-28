import Foundation
import Testing

@testable import LanternKit

private func scan(start: Int = 1_798_714_800, bytes: Int = 11_000) -> DiskScan {
    let start = Date(second: start)
    let used = FolderUse(bytes: bytes, lastUsed: start - 86_400, refused: 2)
    return DiskScan(
        start: start, end: start + 13,
        places: [
            .toolCaches: PlaceReading(.read(used), date: start + 1),
            .docker: PlaceReading(.notAllowed, date: start + 2),
            .downloads: PlaceReading(.notFound, date: start + 3),
        ],
        projects: [
            DependencyProject(
                path: "/Users/loom/Code/shuttle", folders: 2, bytes: 5_000, lastTouched: nil)
        ])
}

@Test func theRecordKeepsTheLastFullScan() throws {
    let folder = try TemporaryFolder()
    do {
        let record = try Record(folder: folder.url)
        #expect(try record.lastScan() == nil)
        try record.keep(scan(bytes: 1))
        try record.keep(scan(start: 1_798_800_000))
    }

    let record = try Record(folder: folder.url)
    #expect(try record.lastScan() == scan(start: 1_798_800_000))
    #expect(try record.database.rows("SELECT count(*) FROM scan") { $0.int(0) } == [1])
}

@Test(arguments: ["", "not JSON", #"{"places": 7}"#])
func aScanThatCannotBeReadCountsAsNone(found: String) throws {
    let folder = try TemporaryFolder()
    let record = try Record(folder: folder.url)
    try record.keep(scan())
    try record.database.run("UPDATE scan SET found = ?", .text(found))

    #expect(try record.lastScan() == nil)
}
