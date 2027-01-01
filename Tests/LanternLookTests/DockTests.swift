import AppKit
import LanternPretend
import Testing

@testable import LanternKit
@testable import LanternLook

/// The app as `main.swift` makes it, with a folder of its own, but for what is outside Lantern. Its Dock is pretend
/// (plan 09, D11), unless the test gives another.
@MainActor
private final class AppTrial {
    let folder: URL
    let engine: Engine
    let dock = PretendDock()
    let app: LanternApp

    init(dock: (any Dock)? = nil, isWindowUnseen: Bool = false) throws {
        folder = FileManager.default.temporaryDirectory.appending(
            path: "lantern-test-\(UUID().uuidString)")
        let engine = try Engine(mac: .pretend(), folder: folder)
        self.engine = engine
        app = LanternApp(
            engine: AppEngine { engine }, folder: folder, actions: PretendFileActions(),
            notices: PretendNoticeCenter(), loginItems: PretendLoginItems(),
            chooser: PretendFolderChooser(), appearance: PretendAppAppearance(),
            dock: dock ?? self.dock, announcer: PretendAnnouncer(),
            isWindowUnseen: isWindowUnseen, say: { _ in })
    }

    /// Opens the window as the popover, the menus and a second start do, and waits until it is there.
    func open(_ destination: Destination = .lastView) async throws -> MainWindow {
        app.open(destination)
        try await wait(for: "the window") { app.window.window?.isVisible == true }
        return try #require(app.window.window)
    }

    /// The engine is over and its record closed before its folder goes.
    func end() async {
        app.window.window?.close()
        await engine.close()
        try? FileManager.default.removeItem(at: folder)
    }
}

/// Plan 09, D11: the app starts without an icon in the Dock, and asks for none before its window opens.
@MainActor @Test func afterAStartTheDockHasNoIconAndWasAskedForNone() async throws {
    let trial = try AppTrial()
    defer { await trial.end() }

    #expect(!trial.dock.hasIcon)
    #expect(trial.dock.asked.isEmpty)
}

/// Plan 09, D11: the app changes its kind while it runs, and macOS answers whether it has done so. Where it refuses, no
/// icon comes, or none goes, and the app says so, as it says what else goes wrong. The test asks macOS nothing: the
/// answer is its own.
@MainActor @Test func whereMacOSRefusesTheKindOfTheAppTheRealDockSaysSo() {
    var said: [String] = []
    var asked: [NSApplication.ActivationPolicy] = []
    let refused = MacDock(
        say: { said.append($0) },
        change: {
            asked.append($0)
            return false
        })

    refused.showIcon()
    #expect(said == ["macOS has not put the icon of the app into the Dock"])
    refused.hideIcon()
    #expect(
        said == [
            "macOS has not put the icon of the app into the Dock",
            "macOS has not taken the icon of the app out of the Dock",
        ])
    #expect(asked == [.regular, .accessory])

    // Where it does as it is asked, there is nothing to say.
    let done = MacDock(
        say: { said.append($0) },
        change: {
            asked.append($0)
            return true
        })
    done.showIcon()
    done.hideIcon()
    #expect(said.count == 2)
    #expect(asked == [.regular, .accessory, .regular, .accessory])
}

/// Plan 09, D9 and D15. With its icon in the Dock, Lantern is hidden as any app is, with its window open. A click on the
/// lantern brings the app back, and the window with it, for the keys of the popover. That window does not take the
/// keys when the popover is put away: the app is hidden again, as it was found, and the app that had the keyboard has
/// it back. Where the app was not hidden, all is as before (D15).
@Test func putAwayOverAnAppThatWasHiddenThePopoverGivesTheKeyboardBackWhateverIsOpen() {
    #expect(PopoverEnd.putAway.givesKeyboardBack(hasWindow: true, wasHidden: true))
    #expect(PopoverEnd.putAway.givesKeyboardBack(hasWindow: false, wasHidden: true))
    // Something else comes next: a window of ours that was asked for is not to be hidden again.
    #expect(!PopoverEnd.other.givesKeyboardBack(hasWindow: true, wasHidden: true))
    #expect(!PopoverEnd.other.givesKeyboardBack(hasWindow: false, wasHidden: true))

    // An app that was not hidden: as without the question.
    for end in [PopoverEnd.putAway, .other] {
        for hasWindow in [true, false] {
            #expect(
                end.givesKeyboardBack(hasWindow: hasWindow, wasHidden: false)
                    == end.givesKeyboardBack(hasWindow: hasWindow))
        }
    }
}

/// The same for the usual end of a popover, a click in another app. An app that was hidden when the popover opened is
/// hidden again: its window, which came back with it, is not left on the screen behind the app that was clicked. To hide
/// an app that is left takes the keyboard from nobody. Where the app was not hidden, the click changes nothing (D15).
@Test func leftByAClickInAnotherAppThePopoverHidesAnAppThatWasHiddenAgain() {
    #expect(PopoverEnd.clickInAnotherApp.givesKeyboardBack(hasWindow: true, wasHidden: true))
    #expect(PopoverEnd.clickInAnotherApp.givesKeyboardBack(hasWindow: false, wasHidden: true))

    for hasWindow in [true, false] {
        #expect(!PopoverEnd.clickInAnotherApp.givesKeyboardBack(hasWindow: hasWindow))
        #expect(
            !PopoverEnd.clickInAnotherApp.givesKeyboardBack(hasWindow: hasWindow, wasHidden: false))
    }
}

/// A popover that never comes to the screen: it has no engine and nothing to stand under. The test calls what a click
/// and macOS would, and says in place of macOS whether the app is hidden.
@MainActor
private func unseenPopover(over mac: HiddenOrNot, hasWindow: Bool) -> IconPopover {
    struct NoEngine: Error {}
    return IconPopover(
        engine: AppEngine { throw NoEngine() }, open: { _ in }, quit: {},
        hasWindow: { hasWindow }, isHidden: { mac.askWhetherHidden() },
        bringBack: { mac.bringBack() }, giveBack: { mac.keyboardGivenBack += 1 })
}

/// Plan 09, D15, over an app that was hidden. As it opens, the popover asks whether the app is hidden before it brings
/// the app back: asked after, an app that is back would never count as one that was hidden, and would stay on the
/// screen when the popover is put away.
@MainActor @Test func thePopoverAsksWhetherTheAppIsHiddenBeforeItBringsTheAppBack() {
    let mac = HiddenOrNot()
    mac.isHidden = true
    let popover = unseenPopover(over: mac, hasWindow: true)

    popover.bringAppBack()
    #expect(mac.asked == ["is it hidden", "bring it back"])
    #expect(!mac.isHidden)

    // Put away, it hides the app that it found hidden, though a window is open.
    popover.giveKeyboardBack()
    #expect(mac.keyboardGivenBack == 1)
    // That was for the one opening.
    popover.giveKeyboardBack()
    #expect(mac.keyboardGivenBack == 1)
}

/// macOS tells the popover of a click in another app, and that ends it. Over an app that was hidden it hides the app
/// again; over one that was not, the keyboard is given back to nobody, as before (plan 09, D15). The popover is open
/// from the click on the lantern, and comes to the screen only when the engine has answered: here it is ended before
/// that, and the view that it would stand under is gone at once, so nothing is shown.
@MainActor @Test func aClickInAnotherAppEndsThePopoverAndHidesAnAppThatWasHiddenAgain() {
    let mac = HiddenOrNot()
    let popover = unseenPopover(over: mac, hasWindow: true)
    /// A click on the lantern over an app that is hidden or not, what the popover does first as it opens, and then
    /// a click in another app.
    func openAndClickElsewhere(hidden: Bool) {
        mac.isHidden = hidden
        popover.toggle(under: NSView())
        popover.bringAppBack()
        #expect(popover.isOpen)
        popover.clickedInAnotherApp()
        #expect(!popover.isOpen)
    }

    openAndClickElsewhere(hidden: true)
    #expect(mac.keyboardGivenBack == 1)

    openAndClickElsewhere(hidden: false)
    #expect(mac.keyboardGivenBack == 1)
}

extension OnScreen {
    @MainActor @Suite struct DockTests {
        init() {
            keepTheTestsGoing()
            NSApplication.shared.setActivationPolicy(.accessory)
        }

        /// Plan 09, D9. The icon is asked for with the call that opens the window, so it is there when the window is.
        @Test(.timeLimit(.minutes(1)))
        func theIconIsInTheDockFromWhenTheWindowOpensUntilItIsClosed() async throws {
            let trial = try AppTrial()
            defer { await trial.end() }

            let window = try await trial.open()
            #expect(trial.dock.hasIcon)
            // Open already, it only goes to the other view: the Dock is not asked again.
            _ = try await trial.open(.view(.disk))
            #expect(trial.dock.asked == ["show"])

            // Command-W, and its button, do this.
            window.performClose(nil)
            #expect(!window.isVisible)
            #expect(!trial.dock.hasIcon)
            #expect(trial.dock.asked == ["show", "hide"])

            let again = try await trial.open()
            // The closed one was let go (plan 12, D16).
            #expect(again !== window)
            #expect(trial.dock.hasIcon)
            #expect(trial.dock.asked == ["show", "hide", "show"])
        }

        /// Plan 09, D10 and D13: a minimised window is open. A click on the icon in the Dock, of which macOS tells the
        /// app, brings it back.
        @Test(.timeLimit(.minutes(1)))
        func aMinimisedWindowKeepsTheIconAndAClickOnItBringsTheWindowBack() async throws {
            let trial = try AppTrial()
            defer { await trial.end() }
            let window = try await trial.open()

            window.miniaturize(nil)
            try await wait(for: "the window in the Dock") {
                window.isMiniaturized && !trial.app.window.isFollowing
            }
            #expect(trial.dock.hasIcon)

            let leftToMacOS = trial.app.applicationShouldHandleReopen(
                NSApplication.shared, hasVisibleWindows: false)
            #expect(!leftToMacOS)
            try await wait(for: "the window out of the Dock") { !window.isMiniaturized }
            #expect(trial.dock.asked == ["show"])
        }

        /// Plan 09, row 7 and D15. The popover as the app makes it, but for the keyboard, which the test keeps: alone it
        /// brings no icon, and it leaves one that is there. What it does with the keys is as before.
        @Test(.timeLimit(.minutes(1)))
        func thePopoverBringsNoIconAndTakesNoneAway() async throws {
            let trial = try AppTrial()
            defer { await trial.end() }
            let app = trial.app
            let icon = try IconStandIn()
            defer { icon.window.close() }
            var keyboardGivenBack = 0
            let popover = IconPopover(
                engine: AppEngine { [engine = trial.engine] in engine },
                open: { app.open($0) }, quit: {},
                hasWindow: { app.window.takesKeys }, giveBack: { keyboardGivenBack += 1 })
            defer { popover.close() }
            /// A click on the lantern opens it, and a second one puts it away. Where macOS has closed it before the
            /// second click, as for a click in another app, both are done once more.
            func openAndPutAway(_ name: String) async throws {
                var isPutAway = false
                try await wait(for: "the popover \(name), put away by a click") {
                    if popover.window?.isVisible == true, popover.isOpen {
                        popover.toggle(under: icon.button)
                        isPutAway = true
                    } else if !popover.isOpen, popover.window == nil {
                        popover.toggle(under: icon.button)
                    }
                    return isPutAway
                }
                try await wait(for: "no popover \(name)") { popover.window == nil }
            }

            // With no window the keys go back to the app that had them, and no icon comes.
            try await openAndPutAway("with no window")
            #expect(keyboardGivenBack == 1)
            #expect(trial.dock.asked.isEmpty)

            // With the window open the keys stay with it, and so does the icon.
            let window = try await trial.open()
            try await openAndPutAway("over the window")
            #expect(keyboardGivenBack == 1)
            #expect(trial.dock.asked == ["show"])

            // A minimised window takes no keys, and keeps the icon.
            window.miniaturize(nil)
            try await wait(for: "the window in the Dock") {
                window.isMiniaturized && !app.window.isFollowing
            }
            try await openAndPutAway("with the window in the Dock")
            #expect(keyboardGivenBack == 2)
            #expect(trial.dock.asked == ["show"])
        }

        /// Plan 09, D9 and D15: an app that was hidden with its window open, with the popover and the window as the app
        /// makes them, but for what the test says in place of macOS: whether the app is hidden, that it is so no longer
        /// once the popover has brought it back, and the keyboard. The popover asks whether the app is hidden as it
        /// opens, before it brings the app back, and its window with it. Put away, it hides an app that was hidden
        /// again, though a window is open, and so it does when another app is clicked. That holds for the one opening,
        /// and not where a window of ours or the menu comes next.
        @Test(.timeLimit(.minutes(1)))
        func putAwayOverTheWindowOfAnAppThatWasHiddenThePopoverHidesTheAppAgain() async throws {
            let trial = try AppTrial()
            defer { await trial.end() }
            let app = trial.app
            let icon = try IconStandIn()
            defer { icon.window.close() }
            let mac = HiddenOrNot()
            let popover = IconPopover(
                engine: AppEngine { [engine = trial.engine] in engine },
                open: { app.open($0) }, quit: {},
                hasWindow: { app.window.takesKeys }, isHidden: { mac.askWhetherHidden() },
                bringBack: {
                    mac.bringBack()
                    IconPopover.bringRealAppBack()
                }, giveBack: { mac.keyboardGivenBack += 1 })
            defer { popover.close() }
            /// A click on the lantern, over an app that is hidden or not, and once the popover is there, what ends it.
            /// By then the popover has brought the app back, and it is hidden no longer. Where macOS has closed the
            /// popover before its end, as for a click in another app, all is done once more.
            func open(
                _ name: String, hidden: Bool, then end: @MainActor () -> Void
            ) async throws {
                var isEnded = false
                try await wait(for: "the popover \(name), opened and ended") {
                    if popover.window?.isVisible == true, popover.isOpen {
                        end()
                        isEnded = true
                    } else if !popover.isOpen, popover.window == nil {
                        mac.isHidden = hidden
                        popover.toggle(under: icon.button)
                    }
                    return isEnded
                }
                try await wait(for: "no popover \(name)") { popover.window == nil }
            }
            _ = try await trial.open()
            #expect(app.window.takesKeys)

            // D15, as it was: the app was not hidden, and the keys stay with its window.
            try await open("over the window", hidden: false) { popover.toggle(under: icon.button) }
            #expect(mac.keyboardGivenBack == 0)

            // Hidden with its window open: the popover hides it again, and that gives the keyboard back.
            try await open("over the app that was hidden", hidden: true) {
                popover.toggle(under: icon.button)
            }
            #expect(mac.keyboardGivenBack == 1)
            // The window was open all the while: it is not what has changed.
            #expect(app.window.takesKeys)

            // What was so at one opening is forgotten at the next.
            try await open("over the window again", hidden: false) {
                popover.toggle(under: icon.button)
            }
            #expect(mac.keyboardGivenBack == 1)

            // Hidden, and then something else comes, as a window that is asked for: the app closes the popover first,
            // and is not hidden again. Nor is it after the menu of the icon, which gives the keyboard back as well.
            try await open("that something else ends", hidden: true) { popover.close() }
            #expect(mac.keyboardGivenBack == 1)
            popover.giveKeyboardBack()
            #expect(mac.keyboardGivenBack == 1)

            // Hidden, and then another app is clicked, of which macOS tells the popover: the app is hidden again.
            try await open("that a click in another app ends", hidden: true) {
                popover.clickedInAnotherApp()
            }
            #expect(mac.keyboardGivenBack == 2)
            // And the popover asked the Dock for nothing in all this.
            #expect(trial.dock.asked == ["show"])
        }

        /// Plan 09, D12: a trial opens a window that nobody sees, and no icon comes for it.
        @Test(.timeLimit(.minutes(1)))
        func forAWindowThatIsNotSeenTheDockIsNeverAsked() async throws {
            let trial = try AppTrial(isWindowUnseen: true)
            defer { await trial.end() }

            let window = try await trial.open()
            window.close()
            #expect(!trial.app.window.isOpen)
            _ = try await trial.open()

            #expect(trial.dock.asked.isEmpty)
        }

        /// Plan 09, D13: `Quit` in the menu that the Dock gives the icon comes to the app from macOS, as a logout does.
        /// It takes the sheet away as `Quit Lantern` does: macOS does not let an app end under a sheet. The engine of
        /// this app never ran, so there is nothing to wait for.
        @Test(.timeLimit(.minutes(1)))
        func askedByMacOSToEndTheAppTakesTheSheetAwayAsQuitLanternDoes() async throws {
            let trial = try AppTrial(isWindowUnseen: true)
            defer { await trial.end() }
            let app = trial.app
            app.open(.settings)
            try await wait(for: "the sheet") {
                app.window.settingsSheet != nil
                    && app.window.window?.attachedSheet === app.window.settingsSheet
            }

            let reply = app.applicationShouldTerminate(NSApplication.shared)

            #expect(reply == .terminateNow)
            #expect(app.window.settingsSheet == nil)
            try await wait(for: "no sheet") { app.window.window?.attachedSheet == nil }
        }

        /// The real kind of the app of the tests, on a Mac where nobody looks at the Dock: an app of the regular kind has
        /// its icon there, and one of the kind that Lantern starts with has none.
        @Test(.timeLimit(.minutes(1)))
        func theAppIsOfTheKindWithAnIconWhileTheRealDockShowsIt() async throws {
            let app = NSApplication.shared
            let dock = MacDock(say: { _ in })
            defer { app.setActivationPolicy(.accessory) }

            dock.showIcon()
            try await wait(for: "the kind with an icon") { app.activationPolicy() == .regular }
            dock.hideIcon()
            try await wait(for: "the kind without one") { app.activationPolicy() == .accessory }
        }

        /// The same with the real window: it changes the kind of the app as it opens and as it closes, and opens again
        /// after that.
        @Test(.timeLimit(.minutes(1)))
        func theRealWindowChangesTheKindOfTheAppAndOpensAgain() async throws {
            let app = NSApplication.shared
            let trial = try AppTrial(dock: MacDock(say: { _ in }))
            defer {
                await trial.end()
                app.setActivationPolicy(.accessory)
            }

            let window = try await trial.open()
            try await wait(for: "the kind with an icon") { app.activationPolicy() == .regular }

            window.performClose(nil)
            #expect(!window.isVisible)
            try await wait(for: "the kind without one") { app.activationPolicy() == .accessory }

            _ = try await trial.open()
            try await wait(for: "the kind with an icon again") {
                app.activationPolicy() == .regular
            }
        }
    }
}

/// What a test says in place of macOS: whether the app is hidden, which it is no longer once it is brought back, and
/// how often it was given the keyboard to hand back.
@MainActor
private final class HiddenOrNot {
    var isHidden = false
    var keyboardGivenBack = 0
    /// What was asked of it, in that order.
    private(set) var asked: [String] = []

    func askWhetherHidden() -> Bool {
        asked.append("is it hidden")
        return isHidden
    }

    func bringBack() {
        asked.append("bring it back")
        isHidden = false
    }
}

/// A window of the test with a button in it, in the place of the icon in the menu bar.
@MainActor
private final class IconStandIn {
    let window: NSWindow
    let button = NSButton(frame: CGRect(x: 0, y: 0, width: 24, height: 22))

    init() throws {
        let screen = try #require(NSScreen.screens.first).visibleFrame
        window = NSWindow(
            contentRect: CGRect(x: screen.midX, y: screen.maxY - 40, width: 24, height: 22),
            styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView?.addSubview(button)
        window.orderFrontRegardless()
    }
}
