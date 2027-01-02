import Darwin
import Foundation
import LanternPretend
import Testing

@testable import LanternKit

@Test func theDataFolderIsTheOneThatTheEnvironmentNames() throws {
    let home = URL(filePath: "/Users/loom", directoryHint: .isDirectory)

    #expect(
        try DataFolder.url(environment: ["LANTERN_FOLDER": "/tmp/a trial"], home: home).path
            == "/tmp/a trial")
    #expect(
        try DataFolder.url(environment: [:], home: home).path
            == "/Users/loom/Library/Application Support/io.github.alxb1t.lantern")
}

/// A slip in a trial is not to end in the folder of the app.
@Test(arguments: ["", " ", "trial", "~/trial", "./trial"])
func aFolderWithoutAFullPathIsRefused(path: String) {
    #expect(throws: DataFolder.NoFullPath.self) {
        try DataFolder.url(environment: ["LANTERN_FOLDER": path])
    }
}

/// All that lies in a folder, with the content of each file and who may do what with it.
private func everything(in folder: URL) throws -> [String: [String]] {
    let files = FileManager.default
    var found: [String: [String]] = [:]
    for path in try files.subpathsOfDirectory(atPath: folder.path) {
        let file = folder.appending(path: path).path
        let status = try files.attributesOfItem(atPath: file)
        let rights = (status[.posixPermissions] as? Int).map { String($0, radix: 8) } ?? "none"
        let content = files.contents(atPath: file)?.base64EncodedString() ?? "no file"
        found[path] = [rights, content]
    }
    return found
}

/// The engine by itself, in a pretend home folder with the app's own place in it.
@Test func theEngineWritesInItsOwnFolderAlone() async throws {
    let home = try TemporaryFolder()
    try home.write(
        Data("a letter".utf8), to: home.url.appending(path: "Library/Application Support/note.txt"))
    try home.write(Data("a plan".utf8), to: home.url.appending(path: "Documents/plan.txt"))
    let before = try everything(in: home.url)
    let folder = try DataFolder.url(environment: [:], home: home.url)

    let code = "\(Mac.pretendHome)/Developer"
    let found = PretendFolderScanner(
        [code: .read(FolderUse(bytes: 1, lastUsed: nil))],
        projects: [
            code: [
                DependencyProject(path: "\(code)/loom", folders: 1, bytes: 1, lastTouched: nil)
            ]
        ])
    let time = PretendTime()
    do {
        let engine = try Engine(mac: .pretend(folders: found), folder: folder, time: time)
        // A scan of the disk too, and the places that it was refused.
        await engine.scan()
        await engine.settle()
        await engine.readRefusedAgain()
        #expect(await engine.diskState.last?.projects.count == 1)
        time.give(.seconds(3_600))
        await engine.run()
        _ = try await engine.cpuTime(over: .week)
    }

    let own = "Library/Application Support/io.github.alxb1t.lantern"
    let after = try everything(in: home.url)
    #expect(after.filter { !$0.key.hasPrefix(own) } == before)
    // What it keeps tells what the user runs, and when: it is for nobody else.
    #expect(after[own]?.first == "700")
    let files = after.filter { $0.key.hasPrefix(own + "/") }
    #expect(files.keys.contains(own + "/lantern.db"))
    #expect(files.values.allSatisfy { $0.first == "600" })
    #expect(files.keys.contains(own + "/settings.json"))
    #expect(
        files.keys.allSatisfy {
            $0.hasPrefix(own + "/lantern.db") || $0 == own + "/settings.json"
        })
}

/// When each entry below this folder was last written to or changed in its rights, its name or its dates.
private func changes(in folder: URL) throws -> [String: [Date]] {
    let files = FileManager.default
    var found: [String: [Date]] = [:]
    for path in try files.subpathsOfDirectory(atPath: folder.path) {
        var status = stat()
        try #require(lstat(folder.appending(path: path).path, &status) == 0)
        found[path] = [status.st_mtimespec, status.st_ctimespec].map {
            Date(timeIntervalSince1970: Double($0.tv_sec) + Double($0.tv_nsec) / 1e9)
        }
    }
    return found
}

/// The test above gives the engine a pretend scanner. Here the walk of the app goes through a home folder of the test.
@Test func theRealWalkOfAScanChangesNothingOutsideItsOwnFolder() async throws {
    let home = try TemporaryFolder()
    for name in [
        ".cache/loom/thread", ".npm/loom/thread", "Downloads/letter.txt",
        "Developer/loom/.git/HEAD", "Developer/loom/main.js", "Developer/loom/node_modules/thread",
    ] {
        try home.write(Data("a thread".utf8), to: home.url.appending(path: name))
    }
    try FileManager.default.createSymbolicLink(
        atPath: home.url.appending(path: ".cache/round").path, withDestinationPath: ".")
    let folder = try DataFolder.url(environment: [:], home: home.url)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let own = "Library/Application Support/io.github.alxb1t.lantern"
    let outside = { (path: String) in !path.hasPrefix(own) }
    let dates = try changes(in: home.url).filter { outside($0.key) }
    let before = try everything(in: home.url).filter { outside($0.key) }

    var mac = Mac.pretend(folders: FtsFolderScanner())
    mac.home = home.url.path
    do {
        let engine = try Engine(mac: mac, folder: folder, time: PretendTime())
        await engine.scan()
        await engine.settle()
        await engine.readRefusedAgain()
        // It has been through them.
        let last = try #require(await engine.diskState.last)
        #expect(last.places[.toolCaches]?.use?.lastUsed != nil)
        #expect(last.places[.downloads]?.use?.lastUsed != nil)
        #expect(last.projects.map(\.name) == ["loom"])
    }

    // The dates first: a look into a folder changes neither of the two.
    #expect(try changes(in: home.url).filter { outside($0.key) } == dates)
    #expect(try everything(in: home.url).filter { outside($0.key) } == before)
}

/// Plan 07, D6: a folder that is removed goes from the list and the record only.
@Test func aCodeFolderThatIsRemovedStaysOnTheDiskAsItWas() async throws {
    let home = try TemporaryFolder()
    for name in [
        "Developer/loom/.git/HEAD", "Developer/loom/node_modules/thread",
        "Looms/treadle/.git/HEAD", "Looms/treadle/node_modules/thread",
    ] {
        try home.write(Data("a thread".utf8), to: home.url.appending(path: name))
    }
    let folder = try DataFolder.url(environment: [:], home: home.url)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let own = "Library/Application Support/io.github.alxb1t.lantern"
    let outside = { (path: String) in !path.hasPrefix(own) }
    let dates = try changes(in: home.url).filter { outside($0.key) }
    let before = try everything(in: home.url).filter { outside($0.key) }

    var mac = Mac.pretend(folders: FtsFolderScanner())
    mac.home = home.url.path
    do {
        let engine = try Engine(mac: mac, folder: folder, time: PretendTime())
        try await engine.add(codeFolders: ["\(home.url.path)/Looms"])
        await engine.scan()
        await engine.settle()
        #expect(await engine.diskState.last?.projects.map(\.name).sorted() == ["loom", "treadle"])

        try await engine.remove(codeFolder: "\(home.url.path)/Looms")

        #expect(await engine.diskState.last?.projects.map(\.name) == ["loom"])
    }

    #expect(try changes(in: home.url).filter { outside($0.key) } == dates)
    #expect(try everything(in: home.url).filter { outside($0.key) } == before)
}

/// What a file of the app's parts does on purpose, though the scan looks for it.
private let writers = [
    // The lock of the one copy, in the data folder (plan 11, D7).
    "LanternKit/CopyLock.swift": ["O_CREAT"],
    "LanternKit/Record/DataFolder.swift": ["createDirectory", "createFile"],
    "LanternKit/Record/Database.swift": ["sqlite3_open_v2"],
    "LanternKit/Record/Settings.swift": [".write("],
    "LanternKit/Record/WindowMemory.swift": [".write("],
    // What a tool says of its errors goes nowhere.
    "LanternKit/Mac/SystemToolRunner.swift": ["O_WRONLY"],
    // What it says goes to the standard error.
    "app/main.swift": [".write("],
    // What the programs say goes to their standard output or error.
    "LanternTools/Say.swift": [".write("],
    // Their `remove` takes a folder off the list of the code folders (plan 07, D6), and no file from the disk.
    "LanternKit/Rules/CodeFolders.swift": ["remove("],
    "LanternKit/Engine/EngineFolders.swift": ["remove("],
    "LanternKit/Screens/SettingsSession.swift": ["remove("],
]

/// The parts of `Sources/` that are programs of their own and no part of the app. All else is read, also what is new.
private let programs = [
    "cost", "disk", "engine", "peak", "pictures", "readings",
]

/// A little under the number of files that the walk reads today: with fewer it has lost some.
private let floorOfFiles = 250

/// The files of the app below `sources`, each by its path from there.
private func filesOfTheApp(below sources: URL) throws -> [String] {
    try swiftFiles(below: sources).filter { name in !programs.contains { name.hasPrefix($0 + "/") }
    }
}

/// What the net finds wrong in a folder of sources: a file that has other ways to write than it is known to have, and
/// fewer files than `floor`.
private func faultsOfTheWriters(
    in sources: URL, atLeast floor: Int, known: [String: [String]]
) throws -> [String] {
    let names = try filesOfTheApp(below: sources)
    let few = names.count < floor ? ["only \(names.count) files were read"] : []
    return try few
        + Set(names).union(known.keys).sorted().compactMap { name in
            let text =
                try names.contains(name)
                ? String(contentsOf: sources.appending(path: name), encoding: .utf8) : ""
            let found = waysToWrite(in: text)
            return found == Set(known[name] ?? []) ? nil : "\(name): \(found.sorted())"
        }
}

/// The test above sees one run of the engine. This one sees all of the code of the app, for the names of the usual ways
/// to write: a net against a slip, and no proof against a call that is hidden on purpose.
@Test func nothingButTheRecordWrites() throws {
    let sources = packageFolder.appending(path: "Sources")
    #expect(
        try faultsOfTheWriters(in: sources, atLeast: floorOfFiles, known: writers) == [])
    // The floor alone would not miss a small library of the app.
    let parts = try filesOfTheApp(below: sources).map { String($0.prefix { $0 != "/" }) }
    #expect(
        Set(parts).isSuperset(of: ["LanternKit", "LanternLook", "LanternOutside", "app"]))
    // The one database that is opened is the record, in the folder that the engine was given.
    let opened = try filesOfTheApp(below: sources).filter {
        try String(contentsOf: sources.appending(path: $0), encoding: .utf8).contains("Database(")
    }
    #expect(opened == ["LanternKit/Record/Record.swift"])
}

/// Plan 12, row 20: a file in a subfolder, and a library that is new, are read too.
@Test(arguments: ["LanternKit/Looms/Old/Shuttle.swift", "LanternLoom/Shuttle.swift"])
func aWriteInAFileThatMovedIsFound(name: String) throws {
    let folder = try tree([
        "LanternKit/Loom.swift": "let a = 1", name: "try data.write(to: file)",
        // A program of its own, which the app does not have.
        "peak/main.swift": "try data.write(to: file)",
    ])

    #expect(
        try faultsOfTheWriters(in: folder.url, atLeast: 2, known: [:])
            == ["\(name): [\".write(\"]"])
}

@Test func aWalkThatReadsTooFewFilesFails() throws {
    let folder = try tree(["LanternKit/Loom.swift": "let a = 1", "cost/main.swift": ""])

    #expect(
        try faultsOfTheWriters(in: folder.url, atLeast: 2, known: [:])
            == ["only 1 files were read"])
    // A file that is known to write, and that is gone, is a fault too.
    #expect(
        try faultsOfTheWriters(
            in: folder.url, atLeast: 1, known: ["LanternKit/Spool.swift": [".write("]])
            == ["LanternKit/Spool.swift: []"])
}

@Test(arguments: [
    "try text.write(to: file, atomically: true, encoding: .utf8)",
    "try data.write(toFile: path)",
    "try FileHandle(forWritingTo: file)",
    "FileHandle(forUpdatingAtPath: path)",
    "try files.removeItem(at: file)",
    "try files.setAttributes([:], ofItemAtPath: path)",
    "open(path, O_CREAT | O_RDWR, 0o600)",
    #"fopen(path, "w")"#,
    "unlink(path)",
    "UserDefaults.standard.set(true, forKey: name)",
    "@AppStorage(name) var isOn = true",
    "OutputStream(url: file, append: true)",
    #"try database.run("ATTACH ? AS other", .text(path))"#,
    "@SceneStorage(name) var view = 0",
    "try files.evictUbiquitousItem(at: file)",
    "CFPreferencesSetAppValue(key, value, name)",
    "CFPreferencesSetValue(key, value, name, user, host)",
    "NSUbiquitousKeyValueStore.default.set(true, forKey: name)",
    "try files.url(for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: true)",
    "let log = Logger(subsystem: name, category: part)",
    #"os_log("%{public}@", name)"#,
    #"NSLog("%@", name)"#,
])
func aWayToWriteIsFound(code: String) {
    #expect(!waysToWrite(in: code).isEmpty)
}

@Test(arguments: [
    "open(path, O_RDONLY)", "try FileHandle(forReadingFrom: file)",
    "/// It calls `createFile` for that.", "read(output, &piece, piece.count)",
    "try files.url(for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: false)",
    "CFPreferencesCopyAppValue(key, name)",
])
func whatOnlyReadsIsLeftAlone(code: String) {
    #expect(waysToWrite(in: code) == [])
}

private func waysToWrite(in source: String) -> Set<String> {
    let patterns = [
        #"\.write\w*\s*\("#, #"\bforWriting\w*|\bforUpdating\w*"#,
        #"\bcreate(File|Directory|SymbolicLink)\b"#,
        #"\b(remove|move|copy|link|trash|replace)Item\w*|\bevictUbiquitousItem\b"#,
        #"\bsetAttributes\b|\bsetResourceValues?\b"#,
        // `FileManager.url(for:in:appropriateFor:create:)` makes the folder that it names.
        #"\bcreate:\s*true\b"#,
        #"\bO_(WRONLY|RDWR|CREAT|TRUNC|APPEND)\b"#,
        #"\b(fopen|freopen|creat|mkdir|mkdtemp|mkstemp|mkfifo|unlink|rmdir|rename|remove|truncate)\s*\("#,
        #"\b(symlink|link|chmod|chown|utimes|setxattr|copyfile|clonefile)\s*\("#,
        #"\b(UserDefaults|AppStorage|SceneStorage|OutputStream|NSKeyedArchiver|NSFileCoordinator)\b"#,
        // What macOS keeps for the app, here or in the cloud.
        #"\bCFPreferencesSet\w*|\bNSUbiquitousKeyValueStore\b"#,
        // The system's log is a place too, and it keeps what is put into it.
        #"\bLogger\b|\bos_log\w*|\bOSLog\w*|\bNSLog\b"#,
        #"\bsqlite3_open\w*|\bATTACH\b|\bVACUUM\b"#,
    ]
    return Set(matches(of: patterns, in: source))
}
