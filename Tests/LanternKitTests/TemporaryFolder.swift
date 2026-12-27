import Foundation

/// A folder of a test's own. It is gone, with all that is in it, when the test lets go of it.
final class TemporaryFolder {
    let url = FileManager.default.temporaryDirectory
        .appending(path: "lantern-test-\(UUID().uuidString)")
    private var closed: [URL] = []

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

    /// Lets nobody read this folder or this file in it.
    func close(_ url: URL) throws {
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: url.path)
        closed.append(url)
    }
}
