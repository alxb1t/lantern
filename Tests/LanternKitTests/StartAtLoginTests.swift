import Foundation
import LanternPretend
import Testing

@testable import LanternKit

private let home = "/Users/loom"

/// The app at this place, on a Mac with these login items, with settings of its own.
@MainActor
private struct Trial {
    let folder: TemporaryFolder
    let items: PretendLoginItems
    let settings: SettingsStore
    let start: StartAtLogin

    init(
        _ bundle: String = "/Applications/Lantern.app", state: LoginState = .absent,
        items: PretendLoginItems? = nil, folder: TemporaryFolder? = nil
    ) throws {
        self.folder = try folder ?? TemporaryFolder()
        self.items = items ?? PretendLoginItems(state)
        settings = SettingsStore(folder: self.folder.url)
        start = StartAtLogin(self.items, settings: settings, bundle: bundle, home: home)
    }
}

@MainActor
@Test(arguments: [
    "/Applications/Lantern.app", "/Users/loom/Applications/Lantern.app",
    "/Users/loom/Applications/Looms/Lantern.app",
])
func theFirstStartFromAnApplicationsFolderAddsTheApp(bundle: String) throws {
    let trial = try Trial(bundle)

    try trial.start.appStarted()

    #expect(trial.items.asked == ["register"])
    #expect(trial.start.isOn)
}

/// Nothing in a build folder registers, at no start and by no press of the switch. It does not take out the entry of the
/// installed app either.
@MainActor
@Test(arguments: [
    "/Users/loom/looms/.build/Lantern.app", "/Users/loom/looms/.build/trial/Lantern.app",
])
func fromABuildFolderNothingIsRegistered(bundle: String) throws {
    let trial = try Trial(bundle)
    let installed = try Trial(bundle, state: .present)

    try trial.start.appStarted()
    try trial.start.set(false)
    try trial.start.set(true)
    try installed.start.set(false)

    #expect(trial.items.asked == [])
    #expect(installed.items.asked == [])
    #expect(trial.start.isOn)
    #expect(!installed.start.isOn)
}

@MainActor
@Test(arguments: [
    "/Applications Old/Lantern.app", "/Users/loom/Applications.bak/Lantern.app",
    "/Users/acme/Applications/Lantern.app", "/Applications/../tmp/Lantern.app",
    "/Users/loom/Applications/../Downloads/Lantern.app",
])
func aPathThatOnlyBeginsAlikeIsNoApplicationsFolder(bundle: String) throws {
    let trial = try Trial(bundle)

    try trial.start.appStarted()

    #expect(trial.items.asked == [])
}

@MainActor
@Test func anEntryThatIsThereIsNotAddedAgain() throws {
    let trial = try Trial(state: .present)

    try trial.start.appStarted()
    try trial.start.set(true)

    #expect(trial.items.asked == [])
}

/// What the user has turned off in System Settings stays so.
@MainActor
@Test func oneThatIsTurnedOffIsLeftSo() throws {
    let trial = try Trial(state: .turnedOff)

    try trial.start.appStarted()
    try trial.start.set(true)

    #expect(trial.items.asked == [])
    #expect(trial.items.state == .turnedOff)
    #expect(trial.start.isTurnedOff)
}

@MainActor
@Test func offTakesTheEntryOutAndANewStartLeavesItOut() throws {
    let trial = try Trial()
    try trial.start.appStarted()

    try trial.start.set(false)
    let next = try Trial(items: trial.items, folder: trial.folder)
    try next.start.appStarted()

    #expect(trial.items.asked == ["register", "unregister"])
    #expect(!next.start.isOn)
}

@MainActor
@Test func theSwitchActsAtOnce() throws {
    let trial = try Trial()

    try trial.start.set(false)
    #expect(trial.items.asked == [])
    try trial.start.set(true)

    #expect(trial.items.asked == ["register"])
    #expect(trial.start.isOn)
}

@MainActor
@Test func anErrorIsThrownAndTheSettingHolds() throws {
    let folder = try TemporaryFolder()
    let settings = SettingsStore(folder: folder.url)
    func start(_ state: LoginState) -> StartAtLogin {
        let items = PretendLoginItems(state)
        items.refuses = true
        return StartAtLogin(
            items, settings: settings, bundle: "/Applications/Lantern.app", home: home)
    }

    #expect(throws: PretendLoginItems.Refused.self) { try start(.absent).appStarted() }
    #expect(throws: PretendLoginItems.Refused.self) { try start(.present).set(false) }
    #expect(!SettingsStore(folder: folder.url).now.startsAtLogin)
    #expect(throws: PretendLoginItems.Refused.self) { try start(.absent).set(true) }
    #expect(SettingsStore(folder: folder.url).now.startsAtLogin)
}

/// The login items are set all the same when the settings cannot be written.
@MainActor
@Test func aSettingThatCannotBeWrittenIsThrownAndTheSwitchActsAllTheSame() throws {
    let folder = try TemporaryFolder()
    try folder.write(Data("no folder".utf8), to: folder.url.appending(path: "taken"))
    let items = PretendLoginItems(.present)
    let start = StartAtLogin(
        items, settings: SettingsStore(folder: folder.url.appending(path: "taken")),
        bundle: "/Applications/Lantern.app", home: home)

    #expect(throws: (any Error).self) { try start.set(false) }

    #expect(items.asked == ["unregister"])
    #expect(!start.isOn)
}

/// In an Applications folder the switch shows whether Lantern is in the login items, whatever was asked for.
@MainActor
@Test(arguments: [(LoginState.absent, true), (.present, false)])
func aPressThatMacOSRefusesLeavesTheSwitchAsThingsAre(state: LoginState, pressed: Bool) throws {
    let trial = try Trial(state: state)
    trial.items.refuses = true

    #expect(throws: PretendLoginItems.Refused.self) { try trial.start.set(pressed) }

    #expect(trial.start.isOn == !pressed)
    #expect(trial.settings.now.startsAtLogin == pressed)
}

/// Elsewhere nothing is done to the login items, so the switch shows what the next start from there goes by.
@MainActor
@Test func elsewhereTheSwitchShowsTheSetting() throws {
    let trial = try Trial("/Users/loom/looms/.build/Lantern.app", state: .present)

    try trial.start.set(false)
    #expect(!trial.start.isOn)
    try trial.start.set(true)
    #expect(trial.start.isOn)
}

/// The setting is what the next start goes by: what macOS refused is tried again then.
@MainActor
@Test(arguments: [(LoginState.absent, true), (.present, false)])
func theNextStartTriesAgainWhatMacOSRefused(state: LoginState, pressed: Bool) throws {
    let trial = try Trial(state: state)
    trial.items.refuses = true
    #expect(throws: PretendLoginItems.Refused.self) { try trial.start.set(pressed) }
    trial.items.refuses = false

    let next = try Trial(items: trial.items, folder: trial.folder)
    try next.start.appStarted()

    #expect(trial.items.state == (pressed ? .present : .absent))
    #expect(next.start.isOn == pressed)
}

/// Turned off in System Settings it stays so, also when the switch of Lantern is off.
@MainActor
@Test func aStartWithTheSwitchOffLeavesOneThatIsTurnedOff() throws {
    let trial = try Trial(state: .turnedOff)
    try trial.settings.change { $0.startsAtLogin = false }

    try trial.start.appStarted()

    #expect(trial.items.asked == [])
}

/// A trial and `make engine`'s like have a data folder of their own, with fresh settings: they leave the login items
/// of the Mac alone.
@MainActor
@Test func theLoginItemsOfAnAppThatStandsApartAreNeverThereAndTakeNothing() throws {
    let folder = try TemporaryFolder()
    let settings = SettingsStore(folder: folder.url)
    let items = UntouchedLoginItems()
    let start = StartAtLogin(
        items, settings: settings, bundle: "/Applications/Lantern.app", home: home)

    try start.appStarted()
    try start.set(true)

    #expect(items.state == .absent)
    #expect(!start.isOn)
    try items.register()
    #expect(items.state == .absent)
}
