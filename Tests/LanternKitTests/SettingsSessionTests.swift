import Foundation
import LanternPretend
import Testing

@testable import LanternKit

private let home = Mac.pretendHome
private let code = "\(home)/Developer"
private let looms = "\(home)/Looms"

private let folders = PretendFolderScanner(
    [code: .read(FolderUse(bytes: 0, lastUsed: nil))],
    projects: [
        looms: [DependencyProject(path: "\(looms)/treadle", folders: 1, bytes: 9, lastTouched: nil)]
    ])

/// The settings sheet on a pretend Mac, with a data folder of its own.
@MainActor
private final class Sheet {
    let folder: TemporaryFolder
    let engine: Engine?
    let settings: SettingsStore
    let loginItems = PretendLoginItems()
    /// The app's, under a macOS that is dark.
    let appearance = PretendAppAppearance(.dark)
    let notices: PretendNoticeCenter
    let chooser = PretendFolderChooser()
    private(set) var said: [String] = []
    private(set) var shown: [SettingsContent] = []
    private(set) var session: SettingsSession!

    /// Without an engine the settings are kept all the same.
    init(
        in folder: TemporaryFolder? = nil, hasEngine: Bool = true,
        notices: NoticePermission = .allowed
    ) throws {
        let folder = try folder ?? TemporaryFolder()
        self.folder = folder
        var mac = Mac.pretend()
        mac.folders = folders
        let engine = hasEngine ? try Engine(mac: mac, folder: folder.url) : nil
        self.engine = engine
        if let engine { folder.engine = engine }
        settings = engine?.settings ?? SettingsStore(folder: folder.url)
        self.notices = PretendNoticeCenter(notices)
        session = SettingsSession(
            AppEngine {
                guard let engine else { throw CocoaError(.featureUnsupported) }
                return engine
            }, settings: settings,
            login: StartAtLogin(
                loginItems, settings: settings, bundle: "/Applications/Lantern.app"),
            appearance: ChosenAppearance(appearance, settings: settings),
            notices: self.notices, chooser: chooser,
            say: { [weak self] in self?.said.append($0) },
            show: { [weak self] in self?.shown.append($0) })
    }

    var content: SettingsContent? { shown.last }
    var names: [String] { content?.folders.map(\.name) ?? [] }

    func open() async -> Sheet {
        session.open()
        await session.settled()
        return self
    }

    func take(_ step: SettingsStep) async {
        session.take(step)
        await session.settled()
    }

    func comeBack() async {
        session.appBecameActive()
        await session.settled()
    }
}

@MainActor @Test func atAFirstStartAllIsOnAndOnlyAddFolderStandsUnderTheHeading() async throws {
    let sheet = try Sheet()
    // As the app has added itself at its start.
    sheet.loginItems.state = .present
    _ = await sheet.open()

    #expect(sheet.content == SettingsContent())
}

@MainActor @Test func eachSwitchOfTheNotificationsHoldsAtOnceAndAfterANewStart() async throws {
    let folder = try TemporaryFolder()
    let first = try await Sheet(in: folder, hasEngine: false).open()

    await first.take(.tellOfOverload(false))
    #expect(first.content?.tellsOfOverload == false)
    #expect(first.content?.tellsOfHealth == true)
    await first.take(.tellOfHealth(false))
    #expect(first.content?.tellsOfHealth == false)

    let second = try await Sheet(in: folder, hasEngine: false).open()
    #expect(second.content?.tellsOfOverload == false)
    #expect(second.content?.tellsOfHealth == false)
    await second.take(.tellOfOverload(true))

    let third = try await Sheet(in: folder, hasEngine: false).open()
    #expect(third.content?.tellsOfOverload == true)
    #expect(third.content?.tellsOfHealth == false)
}

/// Plan 09: under a macOS that is dark.
@MainActor
@Test(arguments: [true, false])
func theChoiceOfTheAppearanceHoldsAtOnceAndAfterANewStart(hasEngine: Bool) async throws {
    let folder = try TemporaryFolder()
    do {
        let first = try await Sheet(in: folder, hasEngine: hasEngine).open()
        #expect(first.content?.appearance == .auto)
        #expect(first.appearance.shown == .dark)

        await first.take(.appearance(.light))

        #expect(first.content?.appearance == .light)
        #expect(first.appearance.shown == .light)
        #expect(first.said == [])
    }
    try await folder.engineIsGone()

    let second = try await Sheet(in: folder, hasEngine: hasEngine).open()
    #expect(second.content?.appearance == .light)
    #expect(second.appearance.shown == .light)

    await second.take(.appearance(.auto))
    #expect(second.content?.appearance == .auto)
    #expect(second.appearance.shown == .dark)
}

@MainActor @Test func anEntryThatThisLanternDoesNotKnowStaysInTheFile() async throws {
    let folder = try TemporaryFolder()
    let file = folder.url.appending(path: "settings.json")
    try folder.write(Data(#"{"colour": "green"}"#.utf8), to: file)
    let sheet = try await Sheet(in: folder).open()

    await sheet.take(.tellOfHealth(false))

    let written = try JSONSerialization.jsonObject(with: Data(contentsOf: file))
    #expect((written as? [String: Any])?["colour"] as? String == "green")
}

@MainActor @Test func aChangeThatCannotBeWrittenHoldsAndIsSaid() async throws {
    let folder = try TemporaryFolder()
    // A file where the folder of the data should be: nothing can be written in it.
    let file = folder.url.appending(path: "taken")
    try folder.write(Data(), to: file)
    var said: [String] = []
    var content: SettingsContent?
    let settings = SettingsStore(folder: file)
    let appearance = PretendAppAppearance(.light)
    let session = SettingsSession(
        AppEngine { throw CocoaError(.featureUnsupported) }, settings: settings,
        login: StartAtLogin(PretendLoginItems(), settings: settings, bundle: ""),
        appearance: ChosenAppearance(appearance, settings: settings),
        notices: PretendNoticeCenter(), chooser: PretendFolderChooser([looms]),
        say: { said.append($0) }, show: { content = $0 })
    session.open()

    session.take(.tellOfOverload(false))
    session.take(.appearance(.dark))
    session.take(.addFolder)
    await session.settled()

    #expect(content?.tellsOfOverload == false)
    #expect(content?.appearance == .dark)
    #expect(appearance.shown == .dark)
    #expect(content?.folders.map(\.path) == [looms])
    #expect(said.count == 3)
    #expect(said.allSatisfy { $0.hasPrefix("The settings could not be written: ") })
}

@MainActor @Test func theSwitchOfTheStartAtLoginAsksForItAndAnErrorIsSaid() async throws {
    let sheet = try await Sheet().open()
    sheet.loginItems.state = .present

    await sheet.take(.startAtLogin(false))
    #expect(sheet.loginItems.asked == ["unregister"])
    #expect(sheet.content?.startsAtLogin == false)

    sheet.loginItems.refuses = true
    await sheet.take(.startAtLogin(true))
    #expect(sheet.loginItems.asked == ["unregister", "register"])
    // Refused: the switch shows what is so.
    #expect(sheet.content?.startsAtLogin == false)
    #expect(sheet.said.first?.hasPrefix("The login items could not be changed: ") == true)

    sheet.loginItems.refuses = false
    await sheet.take(.startAtLogin(true))
    sheet.loginItems.refuses = true
    await sheet.take(.startAtLogin(false))
    #expect(sheet.content?.startsAtLogin == true)
}

@MainActor @Test func whereMacOSKeepsItOutOfTheLoginItemsTheSwitchIsOffAndSaysSo() async throws {
    let sheet = try Sheet()
    sheet.loginItems.state = .turnedOff
    _ = await sheet.open()

    #expect(sheet.content?.isLoginTurnedOff == true)
    #expect(sheet.content?.startsAtLogin == false)

    // Allowed again in System Settings, and back.
    sheet.loginItems.state = .present
    await sheet.comeBack()
    #expect(sheet.content?.isLoginTurnedOff == false)
    #expect(sheet.content?.startsAtLogin == true)
}

@MainActor
@Test func refusedByMacOSTheSwitchesAreDisabledAndAllowedAgainTheyAreEnabled() async throws {
    let sheet = try await Sheet(notices: .refused).open()

    #expect(sheet.content?.areNoticesTurnedOff == true)
    // They keep what they show.
    #expect(sheet.content?.tellsOfOverload == true)
    #expect(sheet.content?.tellsOfHealth == true)

    sheet.notices.allows = .allowed
    await sheet.comeBack()
    #expect(sheet.content?.areNoticesTurnedOff == false)

    sheet.notices.allows = .refused
    await sheet.comeBack()
    #expect(sheet.content?.areNoticesTurnedOff == true)
    // The sheet never has macOS ask: that is for the first notification.
    #expect(sheet.notices.asked == 0)
}

@MainActor @Test func notAskedYetTheSwitchesAreEnabledAndNobodyIsAsked() async throws {
    let sheet = try await Sheet(notices: .notAsked).open()

    #expect(sheet.content?.areNoticesTurnedOff == false)
    #expect(sheet.notices.asked == 0)
}

@MainActor @Test func aClosedSheetSaysNothing() async throws {
    let sheet = try await Sheet().open()
    sheet.session.close()
    let before = sheet.shown.count

    sheet.notices.allows = .refused
    await sheet.comeBack()

    #expect(sheet.shown.count == before)
}

@MainActor @Test func addFolderTakesWhatIsChosenAndTheNextScanReadsIt() async throws {
    let sheet = try await Sheet().open()
    sheet.chooser.choice = ["\(looms)/", "/Volumes/spool"]

    await sheet.take(.addFolder)

    // The usual folder that this Mac has was there before the first choice.
    #expect(sheet.names == ["~/Developer", "~/Looms", "/Volumes/spool"])
    #expect(sheet.content?.folders.map(\.path) == [code, looms, "/Volumes/spool"])
    #expect(sheet.chooser.opened == 1)
    let engine = try #require(sheet.engine)
    await engine.scan()
    await engine.settle()
    #expect(await engine.diskState.last?.projects.map(\.name) == ["treadle"])

    await sheet.take(.removeFolder(looms))

    #expect(sheet.names == ["~/Developer", "/Volumes/spool"])
    #expect(await engine.diskState.last?.projects == [])
}

@MainActor @Test func theChooserIsNotOpenedOverItself() async throws {
    let sheet = try await Sheet().open()

    sheet.session.take(.addFolder)
    sheet.session.take(.addFolder)
    await sheet.session.settled()

    #expect(sheet.chooser.opened == 1)
}

@MainActor @Test func withoutAnEngineTheSheetWorksAllTheSame() async throws {
    let folder = try TemporaryFolder()
    let sheet = try await Sheet(in: folder, hasEngine: false).open()
    sheet.chooser.choice = ["\(looms)/", code]

    await sheet.take(.addFolder)
    await sheet.take(.removeFolder(code))

    #expect(sheet.content?.folders.map(\.path) == [looms])
    let again = try await Sheet(in: folder, hasEngine: false).open()
    #expect(again.content?.folders.map(\.path) == [looms])
}
