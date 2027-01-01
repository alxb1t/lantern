import Foundation
import LanternPretend
import Testing

@testable import LanternKit

// A folder that the environment names, and that holds somebody else's files, is refused before anything is written
// (plan 11, D11). So is a file named like the record that is another program's database.

private func named(_ folder: URL) throws -> URL {
    try DataFolder.url(environment: ["LANTERN_FOLDER": folder.path])
}

/// All that lies in a folder, with the content of each file.
private func content(of folder: URL) throws -> [String: Data?] {
    var found: [String: Data?] = [:]
    for path in try FileManager.default.subpathsOfDirectory(atPath: folder.path) {
        found[path] = .some(FileManager.default.contents(atPath: folder.appending(path: path).path))
    }
    return found
}

@Test(arguments: [
    ["settings.json": "{\"compilerOptions\": {}}"], ["a letter.txt": "a letter"],
    [".git/HEAD": "ref"], ["window.json": "", "lock": ""], ["lock": "1207"], ["lock/file": ""],
])
func aFolderWithSomebodyElsesFilesIsRefused(files: [String: String]) throws {
    let folder = try TemporaryFolder()
    for (name, text) in files {
        try folder.write(Data(text.utf8), to: folder.url.appending(path: name))
    }
    let before = try content(of: folder.url)

    let error = #expect(throws: DataFolder.NotItsOwn.self) { try named(folder.url) }

    #expect(try content(of: folder.url) == before)
    // It says which variable, which folder, and why.
    let words = error.map { "\($0)" } ?? ""
    #expect(words.contains("LANTERN_FOLDER"))
    #expect(words.contains(folder.url.path))
    #expect(words.contains("lantern.db"))
}

/// The name alone makes no record: what stands beside such a file is somebody else's too, and would be rewritten.
@Test(arguments: ["no database", "a database without a number", "a folder", "a pipe"])
func aFolderWithSomebodyElsesFileByTheNameOfTheRecordIsRefused(what: String) throws {
    let folder = try TemporaryFolder()
    let file = folder.url.appending(path: Record.fileName)
    try folder.write(
        Data("{\"compilerOptions\": {}}".utf8),
        to: folder.url.appending(path: "settings.json"))
    switch what {
    case "no database": try folder.write(Data("a letter".utf8), to: file)
    case "a database without a number":
        try folder.write(Data(), to: file)
        try Database(file: file).run("CREATE TABLE loom (thread TEXT)")
    case "a folder":
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
    default: try #require(mkfifo(file.path, 0o600) == 0)
    }

    #expect(throws: DataFolder.NotItsOwn.self) { try named(folder.url) }
}

/// A record that Lantern has made is taken again, also one of a later form.
@Test(arguments: [false, true])
func aFolderWithARecordIsTaken(isOfALaterForm: Bool) throws {
    let folder = try TemporaryFolder()
    do {
        let record = try Record(folder: folder.url)
        if isOfALaterForm {
            try record.database.run("PRAGMA journal_mode = DELETE")
            try record.database.run("PRAGMA user_version = 99")
        }
    }

    #expect(try named(folder.url).path == folder.url.path)
}

/// Empty, as `mktemp -d` makes it; not there yet; with a record and what stands beside it; and with the empty `lock`
/// that a start leaves when it is stopped before it has made the record.
@Test(arguments: [[], ["lantern.db", "settings.json", "a note"], ["lock"]])
func aFolderThatIsLanternsOrNobodysIsTaken(files: [String]) throws {
    let folder = try TemporaryFolder()
    for name in files { try folder.write(Data(), to: folder.url.appending(path: name)) }

    #expect(try named(folder.url).path == folder.url.path)
    #expect(try named(folder.url.appending(path: "new")).path == folder.url.path + "/new")
}

/// The folder of the app is not named by the environment, and is not looked into.
@Test func theAppsOwnFolderIsNotAskedWhatItHolds() throws {
    let home = try TemporaryFolder()
    let own = home.url.appending(path: "Library/Application Support/io.github.alxb1t.lantern")
    try home.write(Data(), to: own.appending(path: "a note"))

    #expect(try DataFolder.url(environment: [:], home: home.url).path == own.path)
}

@Test(arguments: ["DELETE", "WAL"])
func aDatabaseOfAnotherProgramIsNoRecordAndIsLeftAsItWas(journal: String) throws {
    let folder = try TemporaryFolder()
    let file = folder.url.appending(path: Record.fileName)
    try folder.write(Data(), to: file)
    do {
        let other = try Database(file: file)
        _ = try other.rows("PRAGMA journal_mode = \(journal)") { _ in }
        try other.run("CREATE TABLE loom (thread TEXT)")
        try other.run("INSERT INTO loom VALUES ('red')")
    }
    let before = try content(of: folder.url)

    #expect(throws: RecordError.notARecord) {
        try Engine(mac: .pretend(), folder: folder.url, time: PretendTime())
    }

    #expect(try content(of: folder.url) == before)
}

/// An empty database, with no table, is nobody's: a record begins in it.
@Test func aRecordBeginsInADatabaseWithoutATable() throws {
    let folder = try TemporaryFolder()
    let file = folder.url.appending(path: Record.fileName)
    try folder.write(Data(), to: file)
    do { try Database(file: file).run("PRAGMA user_version = 0") }

    #expect(try Record(folder: folder.url).firstMinute() == nil)
}
