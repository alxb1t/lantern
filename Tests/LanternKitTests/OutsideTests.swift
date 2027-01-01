import Foundation
import LanternPretend
import Testing

@testable import LanternKit

/// Plan 16, D5: what acts outside the app is one value. What is built from it tells the parts that stand in it, and what
/// there is to say arrives in its `say`.
@MainActor
@Test func whatIsBuiltFromTheOutsideTellsItsPartsAndSaysThroughIt() async throws {
    let folder = try TemporaryFolder()
    let looms = "\(Mac.pretendHome)/Looms"
    let notices = PretendNoticeCenter(.refused)
    let loginItems = PretendLoginItems()
    let chooser = PretendFolderChooser([looms])
    let appearance = PretendAppAppearance(.light)
    let activities = PretendActivities()
    var said: [String] = []
    let outside = Outside.pretend(
        notices: notices, loginItems: loginItems, chooser: chooser, appearance: appearance,
        activities: activities, say: { said.append($0) })
    let app = AppEngine { throw CocoaError(.featureUnsupported) }
    let settings = SettingsStore(folder: folder.url)
    var content: SettingsContent?
    let session = SettingsSession(
        app,
        sources: SettingsSources(
            store: settings, outside: outside, bundle: "/Applications/Lantern.app"),
        outside: outside, show: { content = $0 })

    session.open()
    session.take(.startAtLogin(true))
    session.take(.appearance(.dark))
    session.take(.addFolder)
    await session.settled()

    #expect(content?.areNoticesTurnedOff == true)
    #expect(loginItems.asked == ["register"])
    #expect(appearance.shown == .dark)
    #expect(chooser.opened == 1)
    #expect(settings.now.codeFolders == [looms])
    #expect(said.isEmpty)

    loginItems.refuses = true
    session.take(.startAtLogin(false))
    #expect(said.count == 1)
    #expect(said.last?.hasPrefix("The login items could not be changed: ") == true)

    let run = Task {
        await app.run(show: { _ in }, say: outside.say, activities: outside.activities)
    }
    try await wait { said.count == 2 }
    run.cancel()
    await run.value
    #expect(said.last?.hasPrefix("The engine does not run: ") == true)
    #expect(activities.asked == ["begin background"])

    // A file where the folder of the data should be: the place of the window cannot be written.
    let taken = folder.url.appending(path: "taken")
    try folder.write(Data(), to: taken)
    let memory = WindowMemory(folder: taken, outside: outside)
    memory.remember { $0.view = .hogs }
    memory.finish()
    #expect(said.count == 3)
    #expect(said.last?.hasPrefix("The place of the window could not be written: ") == true)
}
