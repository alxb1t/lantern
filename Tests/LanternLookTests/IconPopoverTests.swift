import AppKit
import LanternKit
import LanternPretend
import Testing

@testable import LanternLook
@testable import LanternOutside

/// A window of the test with a button in it, in the place of the icon.
@MainActor
private final class Icon {
    let window: NSWindow
    let button = NSButton(frame: CGRect(x: 0, y: 0, width: 24, height: 22))
    private(set) var asked: [String] = []
    /// Whether the app has a window open beside the popover.
    var hasWindow = false
    private(set) lazy var popover = IconPopover(
        engine: AppEngine { throw NoEngine() },
        open: { self.asked.append("open \($0)") }, quit: { self.asked.append("quit") },
        hasWindow: { self.hasWindow }, giveBack: { self.asked.append("keyboard back") })
    private struct NoEngine: Error {}

    init() throws {
        NSApplication.shared.setActivationPolicy(.accessory)
        let screen = try #require(NSScreen.screens.first).visibleFrame
        window = NSWindow(
            contentRect: CGRect(x: screen.midX, y: screen.maxY - 40, width: 24, height: 22),
            styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView?.addSubview(button)
        window.orderFrontRegardless()
    }

    /// Clicks it, and waits until the popover is there.
    func open() async throws -> NSWindow {
        popover.toggle(under: button)
        try await wait(for: "the popover") { popover.window?.isVisible == true }
        return try #require(popover.window)
    }

    func isGone() async throws {
        try await wait(for: "no popover") { popover.window == nil }
    }
}

extension OnScreen {
    @MainActor @Suite struct IconPopoverTests {
        @Test(.timeLimit(.minutes(1)))
        func aSecondClickClosesIt() async throws {
            let icon = try Icon()
            defer { icon.window.close() }

            let window = try await icon.open()
            #expect(icon.popover.isOpen)
            #expect(window.canBecomeKey, "Its keys would not reach it")
            icon.popover.toggle(under: icon.button)
            #expect(!icon.popover.isOpen)
            #expect(icon.asked == ["keyboard back"])
            try await icon.isGone()

            // And a third opens it again.
            _ = try await icon.open()
            icon.popover.close()
            try await icon.isGone()
            // With a window of the app open, that one has the keyboard.
            icon.hasWindow = true
            _ = try await icon.open()
            icon.popover.toggle(under: icon.button)
            try await icon.isGone()
            #expect(icon.asked == ["keyboard back"])
        }

        @Test(.timeLimit(.minutes(1)))
        func itsKeysReachIt() async throws {
            let icon = try Icon()
            defer { icon.window.close() }

            var window = try await icon.open()
            for (key, code) in [("\u{F701}", 125), ("\u{F701}", 125), ("\r", 36)]
                as [(String, UInt16)]
            {
                window.sendEvent(try press(key, code, in: window))
            }
            #expect(icon.asked == ["open view(LanternKit.Topic.disk)"])
            #expect(!icon.popover.isOpen)
            try await icon.isGone()

            window = try await icon.open()
            window.sendEvent(try press("\u{1B}", 53, in: window))
            #expect(!icon.popover.isOpen)
            // Only Escape gave the keyboard back: after the row the window has it.
            #expect(icon.asked == ["open view(LanternKit.Topic.disk)", "keyboard back"])
            try await icon.isGone()
        }

        @Test(.timeLimit(.minutes(1)))
        func openItGoesFromLightToDarkWithTheApp() async throws {
            let icon = try Icon()
            defer { icon.window.close() }
            let app = NSApplication.shared
            app.appearance = NSAppearance(named: .aqua)
            defer { app.appearance = nil }
            let window = try await icon.open()
            defer { icon.popover.close() }

            for name in [NSAppearance.Name.darkAqua, .aqua] {
                app.appearance = NSAppearance(named: name)
                try await wait(for: "the popover in \(name.rawValue)") {
                    window.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == name
                }
            }
        }

        /// Plan 09: it takes what the app holds, and not the appearance of the menu bar. Dark and light are both held, and
        /// one of them is not what the Mac of the test is set to.
        @Test(.timeLimit(.minutes(1)))
        func itTakesTheChoiceOfTheAppAtOnce() async throws {
            let icon = try Icon()
            defer { icon.window.close() }
            // A choice is saved, so it needs a folder.
            let folder = FileManager.default.temporaryDirectory.appending(
                path: "lantern-test-\(UUID().uuidString)")
            defer { try? FileManager.default.removeItem(at: folder) }
            let chosen = ChosenAppearance(
                MacAppAppearance(), settings: SettingsStore(folder: folder))
            defer { NSApplication.shared.appearance = nil }
            // Chosen before it opens.
            try chosen.set(.dark)
            let window = try await icon.open()
            defer { icon.popover.close() }
            let content = try #require(window.contentView)

            for (choice, name) in [
                (Appearance.dark, NSAppearance.Name.darkAqua), (.light, .aqua), (.dark, .darkAqua),
            ] {
                try chosen.set(choice)

                try await wait(for: "\(choice) popover") {
                    window.effectiveAppearance.bestMatch(from: lightOrDark) == name
                }
                try await wait(for: "ground of the popover in \(choice)") {
                    try hasDrawn(
                        .groundPopoverTop, in: name, at: (Int(content.bounds.width) / 2, 2),
                        of: content)
                }
            }

            // Back to Auto, and it follows macOS again.
            try chosen.set(.auto)
            try await wait(for: "popover in the appearance of macOS") {
                window.effectiveAppearance.bestMatch(from: lightOrDark)
                    == NSApplication.shared.effectiveAppearance.bestMatch(from: lightOrDark)
            }
        }

        /// Test 5 of the design's section 14, for the popover: its own ground, in place of the material of the system.
        @Test(.timeLimit(.minutes(1)))
        func itHasItsOwnGroundUpToItsEdge() async throws {
            let icon = try Icon()
            defer { icon.window.close() }
            let window = try await icon.open()
            defer { icon.popover.close() }
            let content = try #require(window.contentView)
            window.layoutIfNeeded()

            // The room round it is for the arrow, wherever that is. What the design draws has its whole size inside.
            #expect(content.frame.size == window.frame.size)
            #expect(content.safeAreaRect.size == PopoverView.size)

            let picture = try #require(content.bitmapImageRepForCachingDisplay(in: content.bounds))
            content.cacheDisplay(in: content.bounds, to: picture)
            var expected = ColourToken.groundPopoverTop.light
            if window.effectiveAppearance.name == .darkAqua {
                expected = ColourToken.groundPopoverTop.dark
            }
            for (x, y) in [(0, 0), (picture.pixelsWide / 2, 2), (picture.pixelsWide - 1, 0)] {
                let colour = try #require(picture.colorAt(x: x, y: y)?.usingColorSpace(.sRGB))
                let parts = [colour.redComponent, colour.greenComponent, colour.blueComponent]
                for (part, shift) in zip(parts, [UInt32(16), 8, 0]) {
                    #expect(abs(part * 255 - CGFloat((expected >> shift) & 0xFF)) < 3)
                }
            }
        }
    }
}

@MainActor
private func press(_ characters: String, _ code: UInt16, in window: NSWindow) throws -> NSEvent {
    try #require(
        NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
            windowNumber: window.windowNumber, context: nil, characters: characters,
            charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code))
}
