import Foundation

/// The folder of this package, for a test that holds the code against the design.
let packageFolder = URL(filePath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

/// The folder of the design.
let designFolder = packageFolder.appending(path: "docs/design")
