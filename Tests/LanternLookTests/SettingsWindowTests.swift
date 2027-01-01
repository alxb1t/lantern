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
    let login = PretendLoginItems()
    /// The app's, under a macOS that is dark.
    let appearance = PretendAppAppearance(.dark)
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
            settings: .pretend(
                engine, notices: self.notices, chooser: chooser, login: login,
                appearance: appearance))
    }

    var settings: Settings { engine.settings.now }

    private var file: URL { folder.appending(path: SettingsStore.fileName) }

    /// A folder stands in the place of the settings file: nothing can be written there.
    func spoilTheFile() throws {
        try? FileManager.default.removeItem(at: file)
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: true)
    }

    func mendTheFile() throws {
        try FileManager.default.removeItem(at: file)
    }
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

    /// The engine is over and its record closed before its folder goes.
    func end() async {
        window.closeSettings()
        window.window?.close()
        await engine.close()
        try? FileManager.default.removeItem(at: folder)
    }
}

/// Notes each time that it is given the keyboard.
private final class StandInChooser: NSWindow {
    private(set) var timesMadeKey = 0

    override func makeKey() {
        timesMadeKey += 1
        super.makeKey()
    }
}

extension OnScreen.LanternWindowTests {
    /// The repeats that macOS sends while a key is held down.
    private func holdDown(_ window: NSWindow, _ characters: String, code: UInt16) throws {
        for _ in 0..<3 {
            nonisolated(unsafe) let event = try #require(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                    windowNumber: window.windowNumber, context: nil, characters: characters,
                    charactersIgnoringModifiers: characters, isARepeat: true, keyCode: code))
            inOwnLoop(for: 0.2) { window.sendEvent(event) }
        }
    }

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
        defer { await trial.end() }
        let window = try await trial.openWindow()

        try await trial.send(
            "a click on Settings", until: { trial.sheet != nil },
            by: { try click(window, x: 78, y: 494) })

        try await trial.wait(for: "the sheet") { window.attachedSheet === trial.sheet }
        #expect(trial.sheet?.frame.size == CGSize(width: 420, height: 360))
        // The window under it still counts as seen.
        #expect(trial.window.isFollowing)
    }

    @Test(.timeLimit(.minutes(1)))
    func asTheWindowIsClosedSettingsOpensItFirstAndAskedAgainTheSheetStays() async throws {
        let trial = try SheetTrial()
        defer { await trial.end() }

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
        defer { await trial.end() }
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
        defer { await trial.end() }
        _ = try await trial.openWindow()
        let sheet = try await trial.openSheet()

        try await trial.send(
            "a click on the switch of the overload", until: { !trial.settings.tellsOfOverload },
            by: { try tap(sheet, x: 382, y: 174) })

        #expect(trial.window.settingsContent?.tellsOfOverload == false)
        #expect(trial.settings.tellsOfHealth)
    }

    /// The system's switches of the sheet, from the top down.
    private func switches(_ sheet: NSWindow) -> [NSSwitch] {
        func all(_ view: NSView) -> [NSSwitch] {
            (view as? NSSwitch).map { [$0] } ?? view.subviews.flatMap(all)
        }
        return all(sheet.contentView ?? NSView()).sorted {
            $0.convert($0.bounds, to: nil).maxY > $1.convert($1.bounds, to: nil).maxY
        }
    }

    /// The control has moved under the pointer by then: it goes back to what is so.
    @Test(.timeLimit(.minutes(1)))
    func aSwitchThatMacOSRefusesGoesBack() async throws {
        let trial = try SheetTrial()
        defer { await trial.end() }
        trial.login.refuses = true
        _ = try await trial.openWindow()
        let sheet = try await trial.openSheet()
        try await trial.wait(for: "the three switches") { switches(sheet).count == 3 }
        #expect(switches(sheet).map(\.state) == [.off, .on, .on])

        try await trial.send(
            "a click on Start at login", until: { !trial.login.asked.isEmpty },
            by: { try tap(sheet, x: 382, y: 62) })

        try await trial.wait(for: "the switch to go back") {
            switches(sheet).map(\.state) == [.off, .on, .on]
        }
        // It takes the next click, and stays when macOS does what is asked for.
        trial.login.refuses = false
        try await trial.send(
            "the next click", until: { trial.login.state == .present },
            by: { try tap(sheet, x: 382, y: 62) })
        #expect(trial.window.settingsContent?.startsAtLogin == true)
        try await trial.wait(for: "the switch to be on") {
            switches(sheet).map(\.state) == [.on, .on, .on]
        }
    }

    /// Plan 12, D15: the switch has moved under the pointer when the file says no. It goes back, and the sheet grows by
    /// the line under its row, until the next change that is kept.
    @Test(.timeLimit(.minutes(1)))
    func aSwitchThatCannotBeSavedGoesBackAndItsRowSaysSo() async throws {
        let trial = try SheetTrial()
        defer { await trial.end() }
        _ = try await trial.openWindow()
        let sheet = try await trial.openSheet()
        try await trial.wait(for: "the three switches") { switches(sheet).count == 3 }
        #expect(switches(sheet).map(\.state) == [.off, .on, .on])
        try trial.spoilTheFile()

        try await trial.send(
            "a click on the switch of the overload",
            until: { trial.window.settingsContent?.unsaved == [.overload] },
            by: { try tap(sheet, x: 382, y: 174) })

        try await trial.wait(for: "the switch to go back") {
            switches(sheet).map(\.state) == [.off, .on, .on]
        }
        try await trial.wait(for: "the sheet with the line") { sheet.frame.height > 360 }
        #expect(trial.settings.tellsOfOverload)

        // The file can be written again: the same switch takes the next click, and the line goes.
        try trial.mendTheFile()
        try await trial.send(
            "the next click", until: { !trial.settings.tellsOfOverload },
            by: { try tap(sheet, x: 382, y: 174) })
        #expect(trial.window.settingsContent?.unsaved == [])
        try await trial.wait(for: "a lower sheet") { sheet.frame.height == 360 }
        try await trial.wait(for: "the switch to be off") {
            switches(sheet).map(\.state) == [.off, .off, .on]
        }
    }

    /// Plan 12, D15: the lines come in under the rows, and the keyboard goes through the sheet as before. With a file
    /// that cannot be written each stop says by its line that it was the one that was pressed.
    @Test(.timeLimit(.minutes(1)))
    func withLinesUnderTheRowsTheKeyboardKeepsItsOrder() async throws {
        let trial = try SheetTrial()
        defer { await trial.end() }
        // On, so that Space on it is a change.
        trial.login.state = .present
        _ = try await trial.openWindow()
        let sheet = try await trial.openSheet()
        try await trial.wait(for: "the keyboard") { sheet.firstResponder !== sheet }
        try trial.spoilTheFile()
        func unsaved() -> Set<SettingsContent.Row> {
            trial.window.settingsContent?.unsaved ?? []
        }

        try await trial.send(
            "Space on Start at login", until: { unsaved() == [.startAtLogin] },
            by: { try press(sheet, " ", code: 49) })
        try await tab(1, in: sheet, trial)
        try await trial.send(
            "Right on the appearance", until: { unsaved() == [.startAtLogin, .appearance] },
            by: { try press(sheet, "\u{F703}", code: 124) })
        try await tab(1, in: sheet, trial)
        try await trial.send(
            "Space on the switch of the overload",
            until: { unsaved() == [.startAtLogin, .appearance, .overload] },
            by: { try press(sheet, " ", code: 49) })
        try await tab(1, in: sheet, trial)
        try await trial.send(
            "Space on the switch of the health",
            until: { unsaved() == [.startAtLogin, .appearance, .overload, .health] },
            by: { try press(sheet, " ", code: 49) })
        try await tab(1, in: sheet, trial)
        try await trial.send(
            "Space on Add folder", until: { trial.chooser.opened > 0 },
            by: { try press(sheet, " ", code: 49) })
        try await tab(1, in: sheet, trial)
        try await trial.send(
            "Space on Done", until: { trial.isClosed }, by: { try press(sheet, " ", code: 49) })
        // None of it came to be.
        #expect(trial.settings.startsAtLogin && trial.settings.appearance == .auto)
        #expect(trial.settings.tellsOfOverload && trial.settings.tellsOfHealth)
        #expect(trial.login.asked.isEmpty)
    }

    /// The first look has the keyboard on the first switch, without a ring: Tab goes on to the appearance, and from
    /// there to the next switch.
    @Test(.timeLimit(.minutes(1)))
    func tabAndSpaceChangeASwitch() async throws {
        let trial = try SheetTrial()
        defer { await trial.end() }
        _ = try await trial.openWindow()
        let sheet = try await trial.openSheet()

        try await tab(2, in: sheet, trial)
        try await trial.send(
            "Space on the second switch", until: { !trial.settings.tellsOfOverload },
            by: { try press(sheet, " ", code: 49) })
        #expect(trial.settings.tellsOfHealth)
        #expect(trial.settings.startsAtLogin)
        #expect(trial.settings.appearance == .auto)
    }

    /// Plan 09: the keyboard reaches the control between `Start at login` and the first switch of the notifications.
    /// There Left and Right choose, and stay at the first and at the last, so a key that is sent twice changes nothing
    /// more.
    @Test(.timeLimit(.minutes(1)))
    func tabReachesTheAppearanceAfterStartAtLoginAndLeftAndRightChooseThere() async throws {
        let trial = try SheetTrial()
        defer { await trial.end() }
        _ = try await trial.openWindow()
        let sheet = try await trial.openSheet()
        #expect(trial.appearance.held == nil)

        try await tab(1, in: sheet, trial)
        try await trial.send(
            "Right on the appearance", until: { trial.settings.appearance == .dark },
            by: { try press(sheet, "\u{F703}", code: 124) })
        #expect(trial.window.settingsContent?.appearance == .dark)
        #expect(trial.appearance.held == .dark)
        try await trial.send(
            "Left on the appearance", until: { trial.settings.appearance == .auto },
            by: { try press(sheet, "\u{F702}", code: 123) })
        #expect(trial.appearance.held == nil)
        // Space is no key of this stop, and the switches beside it are left as they were.
        try press(sheet, " ", code: 49)
        #expect(trial.settings.appearance == .auto)
        #expect(trial.settings.startsAtLogin)
        #expect(trial.settings.tellsOfOverload)

        try await tab(1, in: sheet, trial)
        try await trial.send(
            "Space on the first switch of the notifications",
            until: { !trial.settings.tellsOfOverload },
            by: { try press(sheet, " ", code: 49) })
        #expect(trial.settings.appearance == .auto)
        #expect(trial.settings.startsAtLogin)
    }

    /// macOS keeps Lantern out of the login items: the first switch takes no keyboard, so the first look has it on the
    /// control of the appearance, and Tab goes on from there to the notifications.
    @Test(.timeLimit(.minutes(1)))
    func underALoginThatIsTurnedOffTheKeyboardBeginsAtTheAppearance() async throws {
        let trial = try SheetTrial()
        defer { await trial.end() }
        trial.login.state = .turnedOff
        _ = try await trial.openWindow()
        let sheet = try await trial.openSheet()
        #expect(trial.window.settingsContent?.isLoginTurnedOff == true)
        // The line of the refusal, with its 6 below, makes the sheet 22 higher.
        try await trial.wait(for: "the sheet with the line of the refusal") {
            sheet.frame.height == 382
        }
        try await trial.wait(for: "the keyboard") { sheet.firstResponder !== sheet }

        try await trial.send(
            "Right at the first look", until: { trial.settings.appearance == .dark },
            by: { try press(sheet, "\u{F703}", code: 124) })
        #expect(trial.login.asked.isEmpty)

        try await tab(1, in: sheet, trial)
        try await trial.send(
            "Space on the first switch of the notifications",
            until: { !trial.settings.tellsOfOverload },
            by: { try press(sheet, " ", code: 49) })
        #expect(trial.settings.appearance == .dark)
    }

    /// Plan 09, *Done when*: the keyboard reaches the control of the appearance between `Start at login` and the
    /// first switch of the notifications. macOS turns Lantern out of the login items while the sheet is open with the
    /// keyboard on `Start at login`, where the first look has it. The keyboard goes on to the control of the
    /// appearance, as at a first look of that state, and Tab from there to the notifications.
    @Test(.timeLimit(.minutes(1)))
    func aLoginThatIsTurnedOffUnderTheKeyboardHandsItOnToTheAppearance() async throws {
        let trial = try SheetTrial()
        defer { await trial.end() }
        _ = try await trial.openWindow()
        let sheet = try await trial.openSheet()
        try await trial.wait(for: "the keyboard") { sheet.firstResponder !== sheet }

        trial.login.state = .turnedOff
        trial.window.appBecameActive()
        try await trial.wait(for: "the sheet with the line of the refusal") {
            sheet.frame.height == 382
        }
        #expect(trial.window.settingsContent?.isLoginTurnedOff == true)

        try await trial.send(
            "Right on the appearance", until: { trial.settings.appearance == .dark },
            by: { try press(sheet, "\u{F703}", code: 124) })
        #expect(trial.chooser.opened == 0)

        try await tab(1, in: sheet, trial)
        try await trial.send(
            "Space on the first switch of the notifications",
            until: { !trial.settings.tellsOfOverload },
            by: { try press(sheet, " ", code: 49) })
        #expect(trial.settings.appearance == .dark)
        #expect(trial.chooser.opened == 0)
    }

    /// The last third of the control is `Dark`, and its middle `Light`. The app is given the choice at once, and the
    /// keyboard goes along with the click: Left goes on from there.
    @Test(.timeLimit(.minutes(1)))
    func aClickOnASegmentChangesTheAppearanceAtOnce() async throws {
        let trial = try SheetTrial()
        defer { await trial.end() }
        _ = try await trial.openWindow()
        let sheet = try await trial.openSheet()
        try await trial.wait(for: "the control of the appearance") {
            segments("Appearance", in: sheet) != nil
        }
        let control = try #require(segments("Appearance", in: sheet))
        #expect(
            (0..<control.segmentCount).map { control.label(forSegment: $0) ?? "" }
                == ["Auto", "Light", "Dark"])
        #expect(control.selectedSegment == 0)
        // It stands in its row, between the first switch and the second, once macOS has laid the sheet out.
        try await trial.wait(for: "the control in its row, 102 down and up to 398") {
            let box = control.convert(control.bounds, to: nil)
            return abs(sheet.frame.height - box.midY - 102) <= 1 && abs(box.maxX - 398) <= 1
        }

        try await trial.send(
            "a click on Light", until: { trial.settings.appearance == .light },
            by: { try click(control, across: 0.5) })
        #expect(trial.window.settingsContent?.appearance == .light)
        #expect(trial.appearance.shown == .light)
        try await trial.wait(for: "the control on Light") { control.selectedSegment == 1 }

        try await trial.send(
            "a click on Dark", until: { trial.settings.appearance == .dark },
            by: { try click(control, across: 0.9) })
        #expect(trial.appearance.shown == .dark)
        trial.appearance.system = .light
        #expect(trial.appearance.shown == .dark)

        try await trial.send(
            "Left after the click", until: { trial.settings.appearance == .auto },
            by: { try press(sheet, "\u{F702}", code: 123) })
        #expect(trial.appearance.held == nil)
        #expect(trial.appearance.shown == .light)
        try await trial.wait(for: "the control on Auto") { control.selectedSegment == 0 }
        // The other settings are as they were.
        #expect(trial.settings.startsAtLogin)
        #expect(trial.settings.tellsOfOverload && trial.settings.tellsOfHealth)
    }

    @Test(.timeLimit(.minutes(1)))
    func addFolderAndTheMinusChangeTheListAndTheHeightOfTheSheet() async throws {
        let trial = try SheetTrial()
        defer { await trial.end() }
        _ = try await trial.openWindow()
        let sheet = try await trial.openSheet()
        trial.chooser.choice = ["\(Mac.pretendHome)/Looms/"]

        try await trial.send(
            "a click on Add folder", until: { trial.window.settingsContent?.folders.count == 1 },
            by: { try tap(sheet, x: 70, y: 283) })
        #expect(sheet.frame.height == 392)

        try await trial.send(
            "a click on the minus", until: { trial.settings.codeFolders == [] },
            by: { try tap(sheet, x: 386, y: 282) })
        try await trial.wait(for: "a lower sheet") { sheet.frame.height == 360 }
    }

    @Test(.timeLimit(.minutes(1)))
    func refusedByMacOSASwitchTakesNoClickUntilItIsAllowedAgain() async throws {
        let trial = try SheetTrial(notices: .refused)
        defer { await trial.end() }
        _ = try await trial.openWindow()
        let sheet = try await trial.openSheet()
        try await trial.wait(for: "the refusal") {
            trial.window.settingsContent?.areNoticesTurnedOff == true
        }
        try await trial.wait(for: "the line below the switches") { sheet.frame.height == 376 }

        try tap(sheet, x: 382, y: 174)
        #expect(trial.settings.tellsOfOverload)

        trial.notices.allows = .allowed
        trial.window.appBecameActive()
        try await trial.wait(for: "a lower sheet") { sheet.frame.height == 360 }
        try await trial.send(
            "a click on the switch", until: { !trial.settings.tellsOfOverload },
            by: { try tap(sheet, x: 382, y: 174) })
    }

    @Test(.timeLimit(.minutes(1)))
    func inTheSmallestWindowTheListScrollsAndDoneStaysInSight() async throws {
        let trial = try SheetTrial(folders: 20)
        defer { await trial.end() }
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
        defer { await trial.end() }
        let window = try await trial.openWindow()
        _ = try await trial.openSheet()

        window.close()

        #expect(trial.sheet == nil)
        #expect(!trial.window.isOpen)
        // Opened again, the window has no sheet.
        _ = try await trial.openWindow()
        #expect(trial.isClosed)
    }

    @Test(.timeLimit(.minutes(1)))
    func aViewThatIsAskedForTakesTheSheetAway() async throws {
        let trial = try SheetTrial()
        defer { await trial.end() }
        _ = try await trial.openWindow()
        _ = try await trial.openSheet()

        trial.window.open(.disk)

        #expect(trial.sheet == nil)
        try await trial.wait(for: "no sheet") { trial.isClosed }
        #expect(trial.window.isOpen)
    }

    /// Command-comma and the popover end in the app, and so does its quitting.
    @Test(.timeLimit(.minutes(1)))
    func theAppOpensTheSheetAndQuittingTakesItAway() async throws {
        let trial = try SheetTrial()
        defer { await trial.end() }
        let engine = trial.engine
        let app = LanternApp(
            engine: AppEngine { engine }, folder: trial.folder,
            actions: PretendFileActions(), notices: PretendNoticeCenter(),
            loginItems: PretendLoginItems(), chooser: PretendFolderChooser(),
            appearance: PretendAppAppearance(), dock: PretendDock(), isWindowUnseen: true,
            say: { _ in })
        defer { app.window.window?.close() }

        app.open(.settings)
        try await trial.wait(for: "the sheet of the app") {
            app.window.settingsSheet != nil
                && app.window.window?.attachedSheet === app.window.settingsSheet
        }

        app.quit()

        #expect(app.window.settingsSheet == nil)
        try await trial.wait(for: "no sheet") { app.window.window?.attachedSheet == nil }
    }

    @Test(.timeLimit(.minutes(1)))
    func aKeyThatIsHeldDownPressesNothingInTheSheet() async throws {
        let trial = try SheetTrial()
        defer { await trial.end() }
        _ = try await trial.openWindow()
        let sheet = try await trial.openSheet()
        try await trial.wait(for: "the keyboard") { sheet.firstResponder !== sheet }
        try await trial.send(
            "Space on the first switch", until: { !trial.settings.startsAtLogin },
            by: { try press(sheet, " ", code: 49) })

        for (characters, code) in [(" ", UInt16(49)), ("\r", 36), ("\u{1B}", 53)] {
            try holdDown(sheet, characters, code: code)
        }
        try await Task.sleep(for: .milliseconds(200))

        #expect(!trial.settings.startsAtLogin)
        #expect(trial.sheet === sheet)
    }

    /// The Return that closed the sheet, held a little long, comes to the sidebar, which has the keyboard again.
    @Test(.timeLimit(.minutes(1)))
    func aKeyThatIsHeldDownDoesNotOpenTheSheetFromTheSidebar() async throws {
        let trial = try SheetTrial()
        defer { await trial.end() }
        let window = try await trial.openWindow()
        try await trial.wait(for: "the keyboard") { window.firstResponder !== window }
        let views = window.firstResponder
        try await trial.send(
            "Tab to Settings", until: { window.firstResponder !== views },
            by: { try press(window, "\t", code: 48) })

        try holdDown(window, " ", code: 49)
        try holdDown(window, "\r", code: 36)
        try await Task.sleep(for: .milliseconds(200))
        #expect(trial.sheet == nil)

        try await trial.send(
            "Space on Settings", until: { trial.sheet != nil },
            by: { try press(window, " ", code: 49) })
    }

    /// Tab, this many times from the first switch, each until the keyboard has gone on.
    private func tab(_ count: Int, in sheet: SettingsSheet, _ trial: SheetTrial) async throws {
        try await trial.wait(for: "the keyboard") { sheet.firstResponder !== sheet }
        for number in 1...count {
            let before = sheet.firstResponder
            try await trial.send(
                "Tab \(number)", until: { sheet.firstResponder !== before },
                by: { try press(sheet, "\t", code: 48) })
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func spaceOnAMinusTakesItsFolderOffAndTheKeyboardGoesOnToTheNext() async throws {
        let trial = try SheetTrial(folders: 3)
        defer { await trial.end() }
        _ = try await trial.openWindow()
        let sheet = try await trial.openSheet()
        try await tab(4, in: sheet, trial)

        // Once each time: a second press would take the next one.
        for left in [2, 1] {
            try press(sheet, " ", code: 49)
            try await trial.wait(for: "\(left) folders") {
                trial.window.settingsContent?.folders.count == left
            }
        }

        #expect(trial.settings.codeFolders == ["\(Mac.pretendHome)/Loom 2"])
    }

    @Test(.timeLimit(.minutes(1)))
    func aClickOnTheMinusThatHasTheKeyboardLeavesItInTheSheet() async throws {
        let trial = try SheetTrial(folders: 2)
        defer { await trial.end() }
        _ = try await trial.openWindow()
        let sheet = try await trial.openSheet()
        try await tab(4, in: sheet, trial)

        // Once: a second click would take the next one.
        try tap(sheet, x: 386, y: 282)
        try await trial.wait(for: "one folder") { trial.settings.codeFolders?.count == 1 }
        try await trial.send(
            "Space on Add folder", until: { trial.chooser.opened > 0 },
            by: { try press(sheet, " ", code: 49) })
        #expect(trial.settings.codeFolders?.count == 1)
    }

    @Test(.timeLimit(.minutes(1)))
    func aSwitchThatIsDisabledUnderTheKeyboardHandsItOn() async throws {
        let trial = try SheetTrial()
        defer { await trial.end() }
        _ = try await trial.openWindow()
        let sheet = try await trial.openSheet()
        try await tab(2, in: sheet, trial)

        trial.notices.allows = .refused
        trial.window.appBecameActive()
        try await trial.wait(for: "the line below the switches") { sheet.frame.height == 376 }

        try await trial.send(
            "Space on Add folder", until: { trial.chooser.opened > 0 },
            by: { try press(sheet, " ", code: 49) })
    }

    /// A window stands in for the chooser of macOS, which no test opens.
    @Test(.timeLimit(.minutes(1)))
    func withAChooserOverTheSheetTheKeysAreItsOwnAndItGoesWithTheSheet() async throws {
        let trial = try SheetTrial()
        defer { await trial.end() }
        _ = try await trial.openWindow()
        let sheet = try await trial.openSheet()
        let chooser = StandInChooser(
            contentRect: CGRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled],
            backing: .buffered, defer: false)
        chooser.isReleasedWhenClosed = false
        sheet.beginSheet(chooser, completionHandler: nil)
        try await trial.wait(for: "the chooser") { sheet.attachedSheet === chooser }

        try press(sheet, "\u{1B}", code: 53)
        #expect(trial.sheet === sheet)

        // Asked for again, the keyboard is for what is on top.
        let before = chooser.timesMadeKey
        trial.window.open()
        #expect(chooser.timesMadeKey > before)

        trial.window.closeSettings()
        try await trial.wait(for: "no chooser") { chooser.sheetParent == nil && trial.isClosed }
    }

    @Test(.timeLimit(.minutes(1)))
    func settingsAskedForWhileTheWindowIsInTheDockBringsItBackWithTheSheet() async throws {
        let trial = try SheetTrial()
        defer { await trial.end() }
        let window = try await trial.openWindow()
        window.miniaturize(nil)
        try await trial.wait(for: "the Dock") {
            window.isMiniaturized && !trial.window.isFollowing
        }

        _ = try await trial.openSheet()

        try await trial.wait(for: "the window out of the Dock") { !window.isMiniaturized }
    }

    /// macOS says that nobody sees the window: the sheet stays.
    @Test(.timeLimit(.minutes(1)))
    func theSheetStaysWhileTheWindowIsCovered() async throws {
        let trial = try SheetTrial()
        defer { await trial.end() }
        let window = try await trial.openWindow()
        let sheet = try await trial.openSheet()

        NotificationCenter.default.post(
            Notification(name: NSWindow.didChangeOcclusionStateNotification, object: window))

        #expect(trial.sheet === sheet)
        #expect(window.attachedSheet === sheet)
    }

    /// Test 5 of the design's section 14, for the sheet: its own ground, in place of the material of the system.
    @Test(.timeLimit(.minutes(1)))
    func theSheetHasItsOwnGroundUpToItsEdge() async throws {
        let trial = try SheetTrial()
        defer { await trial.end() }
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
        func tokenParts(_ token: ColourToken) -> [Double] {
            let value = isDark ? token.dark : token.light
            return [UInt32(16), 8, 0].map { Double((value >> $0) & 0xFF) }
        }
        func colourParts(_ colour: NSColor) throws -> [Double] {
            let colour = try #require(colour.usingColorSpace(.sRGB))
            return [colour.redComponent, colour.greenComponent, colour.blueComponent].map {
                Double($0) * 255
            }
        }
        let top = tokenParts(.groundPopoverTop)
        let bottom = tokenParts(.groundPopoverBottom)
        /// The colour of the ground that is nearest to the one found, this far down from its top to its bottom, and how
        /// far off the worst of the three parts is from it.
        func nearest(to found: [Double], within: ClosedRange<Double>) -> (
            colour: [Double], off: Double
        ) {
            var best = (colour: top, off: Double.infinity)
            for down in stride(from: within.lowerBound, through: within.upperBound, by: 0.01) {
                let colour = zip(top, bottom).map { $0 + down * ($1 - $0) }
                let off = zip(found, colour).map { abs($0 - $1) }.max() ?? 0
                if off < best.off { best = (colour, off) }
            }
            return best
        }
        var system: NSColor?
        sheet.effectiveAppearance.performAsCurrentDrawingAppearance {
            system = NSColor.windowBackgroundColor.usingColorSpace(.sRGB)
        }
        let grey = try colourParts(try #require(system))
        let through = 3.0
        // The top edge is read as that of the popover is, and has the colour of the top. At the lower edge GitHub's Mac
        // has read a colour three eighths of the way back to the top, so any of the lower half is the ground's own there.
        for (name, x, y, down) in [
            ("the top left corner", 0, 0, 0.0...0.0),
            ("the top edge", wide / 2, 2, 0.0...0.0),
            ("the top right corner", wide - 1, 0, 0.0...0.0),
            ("the lower edge", wide / 2, high - 1, 0.5...1.0),
        ] {
            let found = try colourParts(try #require(picture.colorAt(x: x, y: y)))
            let expected = nearest(to: found, within: down)
            #expect(
                expected.off < through,
                "At \(name), \(x) \(y) of \(wide) by \(high): found \(found), expected \(expected.colour)"
            )
            // A sheet that keeps the ground of the system is far from that.
            #expect(
                nearest(to: grey, within: down).off > 1.5 * through,
                "At \(name) the grey of the system, \(grey), would pass for the ground")
        }
    }
}
