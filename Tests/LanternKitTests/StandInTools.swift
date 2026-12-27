import Foundation

@testable import LanternKit

/// A folder that holds scripts in the places of the three system tools, so that a test says how a tool
/// behaves. It is gone when the test lets go of it.
final class StandInTools {
    private let root = FileManager.default.temporaryDirectory
        .appending(path: "lantern-stand-ins-\(UUID().uuidString)")

    /// Puts a shell script in the place of one program. The others are missing.
    init(_ program: SystemTool.Program, script: String) throws {
        let file = root.appending(path: program.rawValue)
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("#!/bin/sh\n\(script)\n".utf8).write(to: file)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
    }

    deinit {
        try? FileManager.default.removeItem(at: root)
    }

    /// The real runner, with these tools. A minute is for a slow machine: no test waits for it.
    func runner(limit: Duration = .seconds(60)) -> SystemToolRunner {
        SystemToolRunner(toolsUnder: root.path, limit: limit)
    }
}
