import Foundation

/// The last full scan of the disk: one row, with its start, its end and the rest as JSON, so that it can gain a figure
/// without a new version of the record.
extension Record {
    /// Version 3. `starts` and `ends` are whole seconds since 1970.
    static let scanTables = [
        """
        CREATE TABLE scan (
            id INTEGER PRIMARY KEY, starts INTEGER NOT NULL, ends INTEGER NOT NULL,
            found TEXT NOT NULL)
        """
    ]

    private struct Found: Codable {
        let places: [KnownPlace: PlaceReading]
        let projects: [DependencyProject]
        /// Not in the rows of an older Lantern.
        let codeFolders: [String]?
        let unreadableFolders: [String]?
        let foldersElsewhere: [String]?
        let foldersCutOff: [String]?
    }

    /// Keeps a scan in the place of the one before.
    func keep(_ scan: DiskScan) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = .sortedKeys
        let found = Found(
            places: scan.places, projects: scan.projects, codeFolders: scan.codeFolders,
            unreadableFolders: scan.unreadableFolders, foldersElsewhere: scan.foldersElsewhere,
            foldersCutOff: scan.foldersCutOff)
        let json = String(decoding: try encoder.encode(found), as: UTF8.self)
        try database.run(
            "INSERT OR REPLACE INTO scan VALUES (1, ?, ?, ?)", .int(scan.start.second),
            .int(scan.end.second), .text(json))
    }

    /// Nothing before the first, and when what it found cannot be read.
    func lastScan() throws -> DiskScan? {
        let rows = try database.rows("SELECT starts, ends, found FROM scan") {
            (Date(second: $0.int(0)), Date(second: $0.int(1)), Data(($0.text(2) ?? "").utf8))
        }
        guard let (start, end, json) = rows.first else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        guard let found = try? decoder.decode(Found.self, from: json) else { return nil }
        return DiskScan(
            start: start, end: end, places: found.places, projects: found.projects,
            codeFolders: found.codeFolders, unreadableFolders: found.unreadableFolders ?? [],
            foldersElsewhere: found.foldersElsewhere ?? [],
            foldersCutOff: found.foldersCutOff ?? [])
    }
}
