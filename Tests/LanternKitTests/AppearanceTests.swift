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

/// Plan 09, D1 and D3: the word of System Settings, and the choices in the order of their segments.
@Test func theSheetNamesTheRowAndItsThreeChoicesInOrder() {
    #expect(SettingsContent.appearanceTitle == "Appearance")
    #expect(Appearance.allCases.map(\.name) == ["Auto", "Light", "Dark"])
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

/// The choice on a pretend Mac, with a data folder of its own.
@MainActor
private final class Trial {
    let folder: TemporaryFolder
    let mac: PretendAppAppearance
    let chosen: ChosenAppearance

    /// As after a new start it can go on with the folder of another.
    init(in folder: TemporaryFolder? = nil, under system: ShownAppearance) throws {
        let folder = try folder ?? TemporaryFolder()
        self.folder = folder
        mac = PretendAppAppearance(system)
        chosen = ChosenAppearance(mac, settings: SettingsStore(folder: folder.url))
    }
}

@MainActor
@Test(arguments: [nil, #"{"startsAtLogin": false, "tellsOfHealth": false}"#])
func withoutAChoiceTheAppFollowsMacOSFromLightToDarkAndBack(file: String?) throws {
    let folder = try TemporaryFolder()
    if let file { _ = try settings(of: file, in: folder) }
    let trial = try Trial(in: folder, under: .light)

    #expect(trial.chosen.now == .auto)
    #expect(trial.mac.shown == .light)
    trial.mac.system = .dark
    #expect(trial.mac.shown == .dark)
    trial.mac.system = .light
    #expect(trial.mac.shown == .light)
    #expect(trial.mac.held == nil)
}

@MainActor @Test func aChoiceHoldsAtOnceWhateverMacOSIsSetTo() throws {
    let trial = try Trial(under: .dark)

    try trial.chosen.set(.light)
    #expect(trial.chosen.now == .light)
    #expect(trial.mac.shown == .light)

    trial.mac.system = .light
    try trial.chosen.set(.dark)
    #expect(trial.mac.shown == .dark)
    trial.mac.system = .dark
    #expect(trial.mac.shown == .dark)
    trial.mac.system = .light
    #expect(trial.mac.shown == .dark)

    // Back to Auto, and it follows macOS again.
    try trial.chosen.set(.auto)
    #expect(trial.mac.held == nil)
    #expect(trial.mac.shown == .light)
    trial.mac.system = .dark
    #expect(trial.mac.shown == .dark)
}

@MainActor
@Test(arguments: [
    (Appearance.light, ShownAppearance.light, ShownAppearance.dark), (.dark, .dark, .light),
])
func atAStartTheAppHoldsWhatWasChosenBefore(
    choice: Appearance, shown: ShownAppearance, system: ShownAppearance
) throws {
    let first = try Trial(under: system)
    try first.chosen.set(choice)

    let second = try Trial(in: first.folder, under: system)

    #expect(second.chosen.now == choice)
    #expect(second.mac.shown == shown)
}

/// Plan 09, D6: *Increase contrast* holds in all three choices.
@MainActor @Test func withIncreaseContrastWhatIsHeldHasHighContrast() throws {
    let trial = try Trial(under: ShownAppearance(isDark: true, isHighContrast: true))

    try trial.chosen.set(.light)
    #expect(trial.mac.shown == ShownAppearance(isDark: false, isHighContrast: true))
    try trial.chosen.set(.dark)
    #expect(trial.mac.shown == ShownAppearance(isDark: true, isHighContrast: true))

    // Turned off in System Settings while the app runs, and on again.
    trial.mac.system.isHighContrast = false
    #expect(trial.mac.shown == .dark)
    trial.mac.system.isHighContrast = true
    #expect(trial.mac.shown == ShownAppearance(isDark: true, isHighContrast: true))

    try trial.chosen.set(.auto)
    trial.mac.system.isHighContrast = false
    #expect(trial.mac.held == nil)
}

/// Plan 12, D15.
@MainActor @Test func aChoiceThatCannotBeWrittenGoesBackAndIsThrown() throws {
    let folder = try TemporaryFolder()
    // A file where the folder of the data should be: nothing can be written in it.
    let file = folder.url.appending(path: "taken")
    try folder.write(Data(), to: file)
    let mac = PretendAppAppearance(.dark)
    let chosen = ChosenAppearance(mac, settings: SettingsStore(folder: file))

    #expect(throws: (any Error).self) { try chosen.set(.light) }

    #expect(chosen.now == .auto)
    #expect(mac.shown == .dark)
}
