import Foundation
import Testing

@testable import LanternKit

// Which start stands apart from the user, and whose variables of the trials count (plan 11, D8).

private let released = "io.github.alxb1t.lantern"
private let both = ["LANTERN_FOLDER": "/tmp/a trial", "LANTERN_UNSEEN": "1"]
private let home = URL(filePath: "/Users/loom", directoryHint: .isDirectory)

@Test(arguments: [released, "com.acme.loom"])
func theReleasedAppIgnoresTheVariablesOfTheTrials(identifier: String) throws {
    let standing = Standing(environment: both, identifier: identifier)

    #expect(!standing.isApart)
    #expect(!standing.isWindowUnseen)
    #expect(
        try DataFolder.url(environment: standing.environment, home: home).path
            == "/Users/loom/Library/Application Support/Lantern")
    let words = try #require(standing.ignored)
    #expect(words.contains("LANTERN_FOLDER") && words.contains("LANTERN_UNSEEN"))
    #expect(!words.contains("\n"))
}

@Test(arguments: ["LANTERN_FOLDER", "LANTERN_UNSEEN"])
func theLineNamesTheVariableThatIsSet(variable: String) throws {
    let words = try #require(
        Standing(environment: [variable: "/tmp/a trial"], identifier: released).ignored)

    #expect(words.contains(variable))
    #expect(words.contains("LANTERN_FOLDER") != words.contains("LANTERN_UNSEEN"))
}

@Test func theReleasedAppWithoutThemSaysNothing() {
    let standing = Standing(environment: ["HOME": "/Users/loom"], identifier: released)

    #expect(!standing.isApart && !standing.isWindowUnseen)
    #expect(standing.ignored == nil)
}

@Test(arguments: [released + ".trial", nil])
func aTrialAndAStartWithoutABundleObeyThem(identifier: String?) throws {
    let standing = Standing(environment: both, identifier: identifier)

    #expect(standing.isApart)
    #expect(standing.isWindowUnseen)
    #expect(
        try DataFolder.url(environment: standing.environment, home: home).path == "/tmp/a trial")
    #expect(standing.ignored == nil)
}

/// Without a bundle the app has no name to be known by, and always stands apart. A trial without a folder of its own
/// has the settings of the user, and so their login items and their notifications.
@Test func withoutTheVariablesOnlyAStartWithoutABundleStandsApart() {
    #expect(Standing(environment: [:], identifier: nil).isApart)
    #expect(!Standing(environment: [:], identifier: released + ".trial").isApart)
    #expect(!Standing(environment: [:], identifier: nil).isWindowUnseen)
}
