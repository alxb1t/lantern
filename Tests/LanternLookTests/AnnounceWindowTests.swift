import AppKit
import LanternPretend
import Testing

@testable import LanternKit
@testable import LanternLook

// What the window has VoiceOver say (plan 14, D2 and D3): each session says it through the window, and only while that
// is open.

private let dockerFolder = KnownPlace.docker.path(in: Mac.pretendHome)

/// Folders whose scan waits at Docker's until the test lets it go, on the thread of the scan.
private final class HeldFolders: FolderScanner {
    private let inner = PretendFolderScanner()
    private let gate = DispatchSemaphore(value: 0)

    func letGo() { gate.signal() }

    func measure(_ path: String, goesOn: () -> Bool) -> FolderAnswer? {
        if path == dockerFolder {
            while gate.wait(timeout: .now() + 0.005) == .timedOut {
                if !goesOn() { return nil }
            }
        }
        return inner.measure(path, goesOn: goesOn)
    }

    func projects(in codeFolder: String, goesOn: () -> Bool) -> [DependencyProject]? {
        inner.projects(in: codeFolder, goesOn: goesOn)
    }

    func isFolder(_ path: String) -> Bool { inner.isFolder(path) }
}

/// A window of the app with a folder of its own, on a pretend Mac, and with an announcer that nobody hears.
@MainActor
private final class AnnounceTrial {
    let folder: URL
    let engine: Engine
    let window: LanternWindow
    let announcer = PretendAnnouncer()
    private var reading: Task<Void, Never>?

    init(mac: Mac = .pretend()) throws {
        keepTheTestsGoing()
        NSApplication.shared.setActivationPolicy(.accessory)
        folder = FileManager.default.temporaryDirectory.appending(
            path: "lantern-test-\(UUID().uuidString)")
        let engine = try Engine(mac: mac, folder: folder)
        self.engine = engine
        window = LanternWindow(
            engine: AppEngine { engine }, memory: WindowMemory(folder: folder),
            actions: PretendFileActions(), settings: .pretend(engine), announcer: announcer)
    }

    /// Has the engine read the Mac, as the app does.
    func read() {
        reading = Task { [engine] in await engine.run() }
    }

    func open(_ view: Topic) async throws {
        window.open(view)
        try await wait(for: "the window") { window.window?.isVisible == true }
    }

    /// Opens Disk and starts a scan, which waits at Docker's.
    func rescan() async throws {
        try await open(.disk)
        try await wait(for: "the Disk view") { window.diskContent != nil }
        window.diskSession.take(.rescan)
        try await wait(for: "the scan") { window.diskContent?.isScanning == true }
    }

    func end() async {
        window.closeSettings()
        window.window?.close()
        reading?.cancel()
        await reading?.value
        await engine.close()
        try? FileManager.default.removeItem(at: folder)
    }
}

extension OnScreen.LanternWindowTests {
    @Test(.timeLimit(.minutes(2)))
    func theEndOfAScanIsSaidAlsoWhenAnotherViewShows() async throws {
        let folders = HeldFolders()
        let trial = try AnnounceTrial(mac: .pretend(folders: folders))
        defer { await trial.end() }
        try await trial.rescan()
        try await trial.open(.hogs)
        #expect(trial.announcer.said == [])

        folders.letGo()
        try await wait(for: "the announcement") { !trial.announcer.said.isEmpty }
        await trial.window.diskSession.settled()

        #expect(trial.announcer.said == ["Scan finished"])
    }

    @Test(.timeLimit(.minutes(2)))
    func theEndOfAScanIsNotSaidWhenTheWindowIsClosed() async throws {
        let folders = HeldFolders()
        let trial = try AnnounceTrial(mac: .pretend(folders: folders))
        defer { await trial.end() }
        try await trial.rescan()
        trial.window.window?.performClose(nil)
        #expect(!trial.window.isOpen)

        folders.letGo()
        await trial.window.diskSession.settled()

        #expect(await trial.engine.diskState.last != nil)
        #expect(trial.announcer.said == [])
    }

    @Test(.timeLimit(.minutes(2)))
    func theEndOfAScanIsSaidWhenTheWindowIsOpenAgainByThen() async throws {
        let folders = HeldFolders()
        let trial = try AnnounceTrial(mac: .pretend(folders: folders))
        defer { await trial.end() }
        try await trial.rescan()
        trial.window.window?.performClose(nil)
        try await trial.open(.health)

        folders.letGo()
        await trial.window.diskSession.settled()

        #expect(trial.announcer.said == ["Scan finished"])
    }

    @Test(.timeLimit(.minutes(2)))
    func aPathCopiedInTheDetailOfAServiceIsSaidThroughTheWindow() async throws {
        let trial = try AnnounceTrial(mac: .withAFailingService(apples: 0))
        defer { await trial.end() }
        trial.read()
        try await trial.open(.hogs)
        trial.window.hogsSession.choose(HogsList.services)
        try await wait(for: "the services") { trial.window.hogsContent?.services != nil }
        trial.window.hogsSession.take(.press(.service(Mac.failing)))
        try await wait(for: "the file of the service") {
            trial.window.hogsContent?.services?.opened?.path != nil
        }

        trial.window.hogsSession.take(.press(.copy(Mac.failing)))

        #expect(trial.announcer.said == ["Path copied"])
    }

    @Test(.timeLimit(.minutes(2)))
    func aSwitchThatIsNotChangedIsSaidThroughTheWindow() async throws {
        let trial = try AnnounceTrial()
        defer { await trial.end() }
        try await trial.open(.load)
        trial.window.openSettings()
        try await wait(for: "the sheet") { trial.window.settingsSheet != nil }
        // A folder stands in the place of the settings file: nothing can be written there.
        let file = trial.folder.appending(path: SettingsStore.fileName)
        try? FileManager.default.removeItem(at: file)
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: true)

        trial.window.settingsSession.take(.tellOfOverload(false))

        #expect(trial.announcer.said == ["Sustained overload was not changed"])
    }
}
