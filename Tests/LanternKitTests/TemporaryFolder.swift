import Foundation

@testable import LanternKit

/// A folder of a test's own. It is gone, with all that is in it, when the test lets go of it. A test has it in one place at a time.
final class TemporaryFolder: @unchecked Sendable {
    let url = FileManager.default.temporaryDirectory
        .appending(path: "lantern-test-\(UUID().uuidString)")
    private var closed: [URL] = []
    /// The engine that a trial opened on this folder last, for as long as it is there.
    weak var engine: Engine? { didSet { isToBeWaitedFor = true } }
    /// From when a trial opens an engine here until that one is seen gone, with its record free.
    private var isToBeWaitedFor = false

    init() throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    deinit {
        for url in closed {
            try? FileManager.default.setAttributes(
                [.posixPermissions: 0o700], ofItemAtPath: url.path)
        }
        try? FileManager.default.removeItem(at: url)
    }

    /// Waits until that engine is gone and has closed its record: only then can the next one have the folder. The test lets
    /// go of it at the end of its scope, but what the engine was doing may hold it for a moment longer, on another thread.
    ///
    /// Where no trial has opened one, the files are not looked at. A test may have put them there as a crash leaves them,
    /// and SQLite repairs what it looks into.
    func engineIsGone() async throws {
        guard isToBeWaitedFor else { return }
        // A limit, so that an engine that stays for good fails its test and does not hang it.
        do {
            try await wait(within: .seconds(60), every: .milliseconds(1)) {
                engine == nil && !isRecordHeld
            }
        } catch is StillWaiting {
            throw EngineStays()
        }
        isToBeWaitedFor = false
    }

    struct EngineStays: Error {}

    /// The record closes a moment after its engine is gone. Without a record nobody holds one.
    private var isRecordHeld: Bool {
        do {
            _ = try Database(file: url.appending(path: Record.fileName))
                .rows("SELECT count(*) FROM minute") { _ in }
            return false
        } catch {
            return (error as? SQLError)?.isBusy == true
        }
    }

    /// Writes a file somewhere below this folder, and makes the folders on the way to it.
    func write(_ data: Data, to file: URL) throws {
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: file)
    }

    /// Lets nobody read this folder or this file in it.
    func close(_ url: URL) throws {
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: url.path)
        closed.append(url)
    }
}

/// A tree of sources with these files, each with its text.
func tree(_ files: [String: String]) throws -> TemporaryFolder {
    let folder = try TemporaryFolder()
    for (name, text) in files {
        try folder.write(Data(text.utf8), to: folder.url.appending(path: name))
    }
    return folder
}
