import Foundation
import Testing

/// The shell function that the Makefile writes on one line as `variable`, as make hands it to the shell.
func shellFunction(of variable: String) throws -> String {
    let makefile = try String(
        contentsOf: packageFolder.appending(path: "Makefile"), encoding: .utf8)
    let name = "\(variable) = "
    let written = try #require(makefile.split(separator: "\n").first { $0.hasPrefix(name) })
    return written.dropFirst(name.count).replacingOccurrences(of: "$$", with: "$")
}
