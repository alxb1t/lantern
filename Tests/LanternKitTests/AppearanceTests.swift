import Foundation
import LanternPretend
import Testing

@testable import LanternKit

/// The settings of a folder that holds this file.
private func settings(of file: String, in folder: TemporaryFolder) throws -> SettingsStore {
    try folder.write(Data(file.utf8), to: folder.url.appending(path: "settings.json"))
    return SettingsStore(folder: folder.url)
}

private func entries(in folder: TemporaryFolder) throws -> [String: Any] {
    let file = folder.url.appending(path: "settings.json")
    let written = try JSONSerialization.jsonObject(with: Data(contentsOf: file))
    return try #require(written as? [String: Any])
}

@Test func atAFirstStartAndWithAFileFromBeforeTheChoiceIsAuto() throws {
    let folder = try TemporaryFolder()

    #expect(SettingsStore(folder: nil).now.appearance == .auto)
    #expect(SettingsStore(folder: folder.url).now.appearance == .auto)
    // As a Lantern from before this choice wrote it.
    let before = try settings(
        of: #"{"startsAtLogin": true, "tellsOfHealth": false, "tellsOfOverload": true}"#,
        in: folder)
    #expect(before.now.appearance == .auto)
    #expect(!before.now.tellsOfHealth)
}

@Test(arguments: [("auto", Appearance.auto), ("light", .light), ("dark", .dark)])
func aChoiceInTheFileIsRead(word: String, choice: Appearance) throws {
    let folder = try TemporaryFolder()

    #expect(try settings(of: #"{"appearance": "\#(word)"}"#, in: folder).now.appearance == choice)
}

@Test(arguments: [#""sepia""#, #""Light""#, "3", "true", #"["dark"]"#])
func whatIsNoChoiceReadsAsAutoAndTheOtherEntriesAreKept(value: String) throws {
    let folder = try TemporaryFolder()
    let store = try settings(
        of: #"{"appearance": \#(value), "colour": "green", "tellsOfHealth": false}"#, in: folder)

    #expect(store.now.appearance == .auto)
    #expect(!store.now.tellsOfHealth)

    try store.change { $0.tellsOfOverload = false }

    let written = try entries(in: folder)
    #expect(written["colour"] as? String == "green")
    #expect(written["tellsOfHealth"] as? Bool == false)
    #expect(written["tellsOfOverload"] as? Bool == false)
    #expect(SettingsStore(folder: folder.url).now.appearance == .auto)
}

@Test(arguments: [(Appearance.light, "light"), (.dark, "dark"), (.auto, "auto")])
func theChoiceIsInTheFileAndHoldsAfterANewStart(choice: Appearance, word: String) throws {
    let folder = try TemporaryFolder()
    let store = try settings(of: #"{"appearance": "sepia", "colour": "green"}"#, in: folder)
    // From another one, so that `auto` is a change too.
    try store.change { $0.appearance = choice == .dark ? .light : .dark }

    try store.change { $0.appearance = choice }

    #expect(store.now.appearance == choice)
    let written = try entries(in: folder)
    #expect(written["appearance"] as? String == word)
    #expect(written["colour"] as? String == "green")
    #expect(SettingsStore(folder: folder.url).now.appearance == choice)
}
