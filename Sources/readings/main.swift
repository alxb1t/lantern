import Foundation
import LanternKit
import LanternTools

// The folder whose size is shown: the one that is given, or what this package is built into, which is there
// after every build. zsh hands on the `~` of `FOLDER=~/.npm` as it is.
let folder =
    CommandLine.arguments.dropFirst().first.map { NSString(string: $0).expandingTildeInPath }
    ?? FileManager.default.currentDirectoryPath + "/.build"

print(Mac.real.report(folder: folder, user: getuid()))
