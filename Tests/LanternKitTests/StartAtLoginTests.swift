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

/// Login items that take nothing.
@MainActor
private final class RefusingItems: LoginItems {
    struct Refused: Error {}

    var state: LoginState

    init(_ state: LoginState) { self.state = state }

    func register() throws { throw Refused() }
    func unregister() throws { throw Refused() }
}

@MainActor
@Test func anErrorIsThrownAndTheSettingHolds() throws {
    let folder = try TemporaryFolder()
    let settings = SettingsStore(folder: folder.url)
    func start(_ state: LoginState) -> StartAtLogin {
        StartAtLogin(
            RefusingItems(state), settings: settings, bundle: "/Applications/Lantern.app",
            home: home)
    }

    #expect(throws: RefusingItems.Refused.self) { try start(.absent).appStarted() }
    #expect(throws: RefusingItems.Refused.self) { try start(.present).set(false) }
    #expect(!start(.present).isOn)
    #expect(throws: RefusingItems.Refused.self) { try start(.absent).set(true) }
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
