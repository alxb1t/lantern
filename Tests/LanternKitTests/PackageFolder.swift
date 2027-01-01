import Foundation

/// The folder of this package, for a test that reads the sources or what is built of them.
let packageFolder = URL(filePath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

/// The folder of the design.
let designFolder = packageFolder.appending(path: "docs/design")
