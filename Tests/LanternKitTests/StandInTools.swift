import Foundation

@testable import LanternKit

/// A folder that holds scripts in the places of the three system tools, so that a test says how a tool
/// behaves. It is gone when the test lets go of it.
struct StandInTools {
    private let root: TemporaryFolder

    /// Puts a shell script in the place of one program. The others are missing.
    init(_ program: SystemTool.Program, script: String) throws {
        root = try TemporaryFolder()
        let file = root.url.appending(path: program.rawValue)
        try root.write(Data("#!/bin/sh\n\(script)\n".utf8), to: file)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
    }

    /// The real runner, with these tools. A minute is for a slow machine: no test waits for it.
    func runner(limit: Duration = .seconds(60)) -> SystemToolRunner {
        SystemToolRunner(toolsUnder: root.url.path, limit: limit)
    }
}
