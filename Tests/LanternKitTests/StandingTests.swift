import Foundation
import LanternPretend
import Testing

@testable import LanternKit

// How a start stands to the user, one of three ways, and whose variables of the trials count (plan 11, D8; plan 13,
// D13).

private let released = "io.github.alxb1t.lantern"
private let both = ["LANTERN_FOLDER": "/tmp/a trial", "LANTERN_UNSEEN": "1"]
private let home = URL(filePath: "/Users/loom", directoryHint: .isDirectory)

@Test(arguments: [released, "com.acme.loom"])
func theReleasedAppIgnoresTheVariablesOfTheTrials(identifier: String) throws {
    let standing = Standing(environment: both, identifier: identifier)

    #expect(standing.answer == .usersOwn)
    #expect(!standing.isWindowUnseen)
    #expect(
        try DataFolder.url(environment: standing.environment, home: home).path
            == "/Users/loom/Library/Application Support/io.github.alxb1t.lantern")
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

    #expect(standing.answer == .usersOwn && !standing.isWindowUnseen)
    #expect(standing.ignored == nil)
}

@Test(arguments: [released + ".trial", nil])
func aTrialAndAStartWithoutABundleObeyThem(identifier: String?) throws {
    let standing = Standing(environment: both, identifier: identifier)

    #expect(standing.answer == .apart)
    #expect(standing.isWindowUnseen)
    #expect(
        try DataFolder.url(environment: standing.environment, home: home).path == "/tmp/a trial")
    #expect(standing.ignored == nil)
}

/// Without a bundle the app has no name to be known by, and no record of the user's is looked for under it.
@Test func aStartWithoutABundleStandsApartAlsoWithoutTheVariables() {
    let standing = Standing(environment: [:], identifier: nil)

    #expect(standing.answer == .apart)
    #expect(!standing.isWindowUnseen)
}

/// A trial without a folder of its own would take the app's record, which is locked for one engine: the app of the user,
/// started after it, would go on without data.
@Test(arguments: [[:], ["LANTERN_UNSEEN": "1"]])
func aTrialWithoutAFolderOfItsOwnIsRefused(environment: [String: String]) throws {
    let standing = Standing(environment: environment, identifier: released + ".trial")

    guard case .refused(let words) = standing.answer else {
        Issue.record("not refused, but \(standing.answer)")
        return
    }
    #expect(words.contains("LANTERN_FOLDER"))
    #expect(!words.contains("\n"))
}

/// `main.swift` gives the notifications and the login items of macOS as the user's own, and those that touch nothing as
/// those apart. Here pretend ones stand for those of macOS: a test makes none of them (plan 13, D21). A start that is
/// refused gets nothing of the user's, should it go on.
@MainActor
@Test(arguments: [
    ([:], released, true), (both, released, true), (both, released + ".trial", false),
    ([:], nil, false), ([:], released + ".trial", false),
])
func theUsersOwnStartAloneGetsWhatActsOnTheMac(
    environment: [String: String], identifier: String?, isOwn: Bool
) {
    let standing = Standing(environment: environment, identifier: identifier)
    let ofTheMac = PretendNoticeCenter()
    let spoken = SpokenNoticeCenter(say: { _ in })
    let entry = PretendLoginItems()
    let untouched = UntouchedLoginItems()

    let notices: any NoticeCenter = standing.choose(usersOwn: ofTheMac, apart: spoken)
    let items: any LoginItems = standing.choose(usersOwn: entry, apart: untouched)

    #expect(notices === (isOwn ? ofTheMac as any NoticeCenter : spoken))
    #expect(items === (isOwn ? entry as any LoginItems : untouched))
}

/// What is not chosen is not made: the notifications of macOS end a program without a bundle.
@MainActor
@Test func onlyWhatIsChosenIsMade() {
    var made: [String] = []
    func part(_ name: String) -> String {
        made.append(name)
        return name
    }

    _ = Standing(environment: [:], identifier: nil)
        .choose(usersOwn: part("of macOS"), apart: part("untouched"))

    #expect(made == ["untouched"])
}
