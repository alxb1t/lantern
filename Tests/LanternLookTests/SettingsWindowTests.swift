import AppKit
import LanternPretend
import Testing

@testable import LanternKit
@testable import LanternLook

/// The window of the app with its settings sheet, with a folder of its own, on a pretend Mac.
@MainActor
private final class SheetTrial {
    let folder: URL
    let engine: Engine
    let notices: PretendNoticeCenter
    let chooser = PretendFolderChooser()
    let window: LanternWindow

    init(notices: NoticePermission = .allowed, folders: Int = 0) throws {
        keepTheTestsGoing()
        NSApplication.shared.setActivationPolicy(.accessory)
        folder = FileManager.default.temporaryDirectory.appending(
            path: "lantern-test-\(UUID().uuidString)")
        let engine = try Engine(mac: .pretend(), folder: folder)
        self.engine = engine
        try engine.settings.change {
            $0.codeFolders = (0..<folders).map { "\(Mac.pretendHome)/Loom \($0)" }
        }
        self.notices = PretendNoticeCenter(notices)
        window = LanternWindow(
            engine: AppEngine { engine }, memory: WindowMemory(folder: folder),
            actions: PretendFileActions(),
            settings: SettingsSources(
                store: engine.settings,
                login: StartAtLogin(
                    PretendLoginItems(), settings: engine.settings,
                    bundle: "/Applications/Lantern.app"), notices: self.notices, chooser: chooser))
    }

    var settings: Settings { engine.settings.now }
    var sheet: SettingsSheet? { window.settingsSheet }

    /// Waits for what comes by itself, and says which did not come.
    func wait(for name: String, until isSo: @MainActor () -> Bool) async throws {
        try await send("Waiting for \(name)", until: isSo, by: {})
    }

    /// Opens the window on Load, and waits until it is there.
    func openWindow() async throws -> MainWindow {
        window.open(.load)
        try await wait(for: "the window") { window.window?.isVisible == true }
        let main = try #require(window.window)
        main.setContentSize(NSSize(width: 760, height: 520))
        main.makeKey()
        return main
    }

    /// Opens the settings, and waits until the sheet is over the window.
    func openSheet() async throws -> SettingsSheet {
        window.openSettings()
        try await wait(for: "the sheet") { sheet != nil && window.window?.attachedSheet === sheet }
        let sheet = try #require(sheet)
        sheet.makeKey()
        return sheet
    }

    var isClosed: Bool { sheet == nil && window.window?.attachedSheet == nil }

    /// Does this again and again until it has had its effect, and says which one had none.
    func send(
        _ name: String, until isDone: @MainActor () -> Bool, by act: @MainActor () throws -> Void
    ) async throws {
        let end = ContinuousClock.now + .seconds(8)
        while !isDone() {
            guard ContinuousClock.now < end else {
                Issue.record(
                    """
                    \(name) does nothing. Sheet: \(String(describing: sheet?.frame)), key: \
                    \(sheet?.isKeyWindow ?? false), keyboard: \
                    \(String(describing: sheet?.firstResponder))
                    """)
                return
            }
            try act()
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    func end() {
        window.closeSettings()
        window.window?.close()
        try? FileManager.default.removeItem(at: folder)
    }
}

extension OnScreen.LanternWindowTests {
    /// A press and a release of the pointer here, counted from the top left of the window. The release waits already
    /// when the press arrives, for a switch of AppKit follows the pointer until it comes.
    private func tap(_ window: NSWindow, x: Double, y: Double) throws {
        func event(_ type: NSEvent.EventType) throws -> NSEvent {
            try #require(
                NSEvent.mouseEvent(
                    with: type, location: CGPoint(x: x, y: window.frame.height - y),
                    modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
                    pressure: type == .leftMouseUp ? 0 : 1))
        }
        nonisolated(unsafe) let down = try event(.leftMouseDown)
        nonisolated(unsafe) let up = try event(.leftMouseUp)
        inOwnLoop(for: 0.3) {
            NSApplication.shared.postEvent(up, atStart: false)
            window.sendEvent(down)
            if let left = NSApplication.shared.nextEvent(
                matching: .leftMouseUp, until: nil, inMode: .default, dequeue: true)
            {
                window.sendEvent(left)
            }
        }
    }

    /// `Done` stands at the bottom right of the sheet.
    private func tapDone(_ sheet: NSWindow) throws {
        try tap(sheet, x: 370, y: sheet.frame.height - 28)
    }

    @Test(.timeLimit(.minutes(1)))
    func settingsOfTheSidebarOpensTheSheet() async throws {
        let trial = try SheetTrial()
        defer { trial.end() }
        let window = try await trial.openWindow()

        try await trial.send(
            "a click on Settings", until: { trial.sheet != nil },
            by: { try click(window, x: 78, y: 494) })

        try await trial.wait(for: "the sheet") { window.attachedSheet === trial.sheet }
        #expect(trial.sheet?.frame.size == CGSize(width: 420, height: 321))
        // The window under it still counts as seen.
        #expect(trial.window.isFollowing)
    }

    @Test(.timeLimit(.minutes(1)))
    func asTheWindowIsClosedSettingsOpensItFirstAndAskedAgainTheSheetStays() async throws {
        let trial = try SheetTrial()
        defer { trial.end() }

        let sheet = try await trial.openSheet()
        #expect(trial.window.isOpen)
        #expect(trial.window.window?.isVisible == true)

        trial.window.openSettings()
        try await Task.sleep(for: .milliseconds(200))
        #expect(trial.sheet === sheet)
        #expect(trial.window.window?.attachedSheet === sheet)
        // macOS asks the app before it ends: a sheet like this one does not hold that up.
        #expect(!sheet.preventsApplicationTerminationWhenModal)
    }

    @Test(.timeLimit(.minutes(1)))
    func doneReturnAndEscapeCloseTheSheet() async throws {
        let trial = try SheetTrial()
        defer { trial.end() }
        _ = try await trial.openWindow()

        var sheet = try await trial.openSheet()
        try await trial.send(
            "a click on Done", until: { trial.isClosed }, by: { try tapDone(sheet) })
        for (name, characters, code) in [
            ("Return", "\r", UInt16(36)), ("Escape", "\u{1B}", 53),
        ] {
            sheet = try await trial.openSheet()
            try await trial.send(
                name, until: { trial.isClosed },
                by: { try press(sheet, characters, code: code) })
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func aClickChangesASwitch() async throws {
        let trial = try SheetTrial()
        defer { trial.end() }
        _ = try await trial.openWindow()
        let sheet = try await trial.openSheet()

        try await trial.send(
            "a click on the switch of the overload", until: { !trial.settings.tellsOfOverload },
            by: { try tap(sheet, x: 382, y: 135) })

        #expect(trial.window.settingsContent?.tellsOfOverload == false)
        #expect(trial.settings.tellsOfHealth)
    }

    /// The first look has the keyboard on the first switch, without a ring: Tab goes on to the next one.
    @Test(.timeLimit(.minutes(1)))
    func tabAndSpaceChangeASwitch() async throws {
        let trial = try SheetTrial()
        defer { trial.end() }
        _ = try await trial.openWindow()
        let sheet = try await trial.openSheet()
        try await trial.wait(for: "the keyboard") { sheet.firstResponder !== sheet }

        let first = sheet.firstResponder
        try await trial.send(
            "Tab", until: { sheet.firstResponder !== first },
            by: { try press(sheet, "\t", code: 48) })
        try await trial.send(
            "Space on the second switch", until: { !trial.settings.tellsOfOverload },
            by: { try press(sheet, " ", code: 49) })
        #expect(trial.settings.tellsOfHealth)
    }

    @Test(.timeLimit(.minutes(1)))
    func addFolderAndTheMinusChangeTheListAndTheHeightOfTheSheet() async throws {
        let trial = try SheetTrial()
        defer { trial.end() }
        _ = try await trial.openWindow()
        let sheet = try await trial.openSheet()
        trial.chooser.choice = ["\(Mac.pretendHome)/Looms/"]

        try await trial.send(
            "a click on Add folder", until: { trial.window.settingsContent?.folders.count == 1 },
            by: { try tap(sheet, x: 70, y: 244) })
        #expect(sheet.frame.height == 353)

        try await trial.send(
            "a click on the minus", until: { trial.settings.codeFolders == [] },
            by: { try tap(sheet, x: 386, y: 243) })
        try await trial.wait(for: "a lower sheet") { sheet.frame.height == 321 }
    }

    @Test(.timeLimit(.minutes(1)))
    func refusedByMacOSASwitchTakesNoClickUntilItIsAllowedAgain() async throws {
        let trial = try SheetTrial(notices: .refused)
        defer { trial.end() }
        _ = try await trial.openWindow()
        let sheet = try await trial.openSheet()
        try await trial.wait(for: "the refusal") {
            trial.window.settingsContent?.areNoticesTurnedOff == true
        }
        try await trial.wait(for: "the line below the switches") { sheet.frame.height == 337 }

        try tap(sheet, x: 382, y: 135)
        #expect(trial.settings.tellsOfOverload)

        trial.notices.allows = .allowed
        trial.window.appBecameActive()
        try await trial.wait(for: "a lower sheet") { sheet.frame.height == 321 }
        try await trial.send(
            "a click on the switch", until: { !trial.settings.tellsOfOverload },
            by: { try tap(sheet, x: 382, y: 135) })
    }

    @Test(.timeLimit(.minutes(1)))
    func inTheSmallestWindowTheListScrollsAndDoneStaysInSight() async throws {
        let trial = try SheetTrial(folders: 20)
        defer { trial.end() }
        let window = try await trial.openWindow()
        let sheet = try await trial.openSheet()
        #expect(sheet.frame.height == 480)

        window.setContentSize(NSSize(width: 680, height: 440))
        try await trial.wait(for: "a lower sheet") { sheet.frame.height == 400 }
        try await trial.send(
            "a click on Done", until: { trial.isClosed }, by: { try tapDone(sheet) })
    }

    @Test(.timeLimit(.minutes(1)))
    func theSheetGoesWithItsWindow() async throws {
        let trial = try SheetTrial()
        defer { trial.end() }
        let window = try await trial.openWindow()
        _ = try await trial.openSheet()

        window.close()

        #expect(trial.sheet == nil)
        #expect(!trial.window.isOpen)
        // Opened again, the window has no sheet.
        _ = try await trial.openWindow()
        #expect(trial.isClosed)
    }

    /// Test 5 of the design's section 14, for the sheet: its own ground, in place of the material of the system.
    @Test(.timeLimit(.minutes(1)))
    func theSheetHasItsOwnGroundUpToItsEdge() async throws {
        let trial = try SheetTrial()
        defer { trial.end() }
        _ = try await trial.openWindow()
        let sheet = try await trial.openSheet()
        let content = try #require(sheet.contentView)
        sheet.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(300))
        #expect(content.frame.size == sheet.frame.size)

        let picture = try #require(content.bitmapImageRepForCachingDisplay(in: content.bounds))
        content.cacheDisplay(in: content.bounds, to: picture)
        let isDark = sheet.effectiveAppearance.name == .darkAqua
        let (wide, high) = (picture.pixelsWide, picture.pixelsHigh)
        let top = ColourToken.groundPopoverTop
        let bottom = ColourToken.groundPopoverBottom
        for (x, y, token) in [
            (0, 0, top), (wide / 2, 2, top), (wide - 1, 0, top), (wide / 2, high - 1, bottom),
        ] {
            let expected = isDark ? token.dark : token.light
            let colour = try #require(picture.colorAt(x: x, y: y)?.usingColorSpace(.sRGB))
            let parts = [colour.redComponent, colour.greenComponent, colour.blueComponent]
            for (part, shift) in zip(parts, [UInt32(16), 8, 0]) {
                #expect(abs(part * 255 - CGFloat((expected >> shift) & 0xFF)) < 3)
            }
        }
    }
}
