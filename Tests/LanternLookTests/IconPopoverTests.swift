import AppKit
import LanternKit
import LanternPretend
import Testing

@testable import LanternLook

/// The popover as macOS shows it, on a screen. That is done on GitHub's Mac alone, where nobody looks at it: on a Mac that is
/// in use it would open in front of the user and take the keyboard.
private let nobodyLooks = ProcessInfo.processInfo.environment["CI"] != nil

/// A window of the test with a button in it, in the place of the icon.
@MainActor
private final class Icon {
    let window: NSWindow
    let button = NSButton(frame: CGRect(x: 0, y: 0, width: 24, height: 22))
    private(set) var asked: [String] = []
    private(set) lazy var popover = IconPopover(
        engine: AppEngine { throw NoEngine() },
        open: { self.asked.append("open \($0)") }, quit: { self.asked.append("quit") })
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
        while popover.window?.isVisible != true { try await Task.sleep(for: .milliseconds(10)) }
        return try #require(popover.window)
    }

    func isGone() async throws {
        while popover.window != nil { try await Task.sleep(for: .milliseconds(10)) }
    }
}

@Suite(.serialized, .enabled(if: nobodyLooks, "It opens a window"))
@MainActor
struct IconPopoverTests {
    @Test(.timeLimit(.minutes(1)))
    func aSecondClickClosesIt() async throws {
        let icon = try Icon()
        defer { icon.window.close() }

        _ = try await icon.open()
        #expect(icon.popover.isOpen)
        icon.popover.toggle(under: icon.button)
        #expect(!icon.popover.isOpen)
        try await icon.isGone()

        // And a third opens it again.
        _ = try await icon.open()
        icon.popover.close()
        try await icon.isGone()
    }

    @Test(.timeLimit(.minutes(1)))
    func itsKeysReachIt() async throws {
        let icon = try Icon()
        defer { icon.window.close() }

        var window = try await icon.open()
        for (key, code) in [("\u{F701}", 125), ("\u{F701}", 125), ("\r", 36)] as [(String, UInt16)]
        {
            window.sendEvent(try press(key, code, in: window))
        }
        #expect(icon.asked == ["open view(LanternKit.Topic.disk)"])
        #expect(!icon.popover.isOpen)
        try await icon.isGone()

        window = try await icon.open()
        window.sendEvent(try press("\u{1B}", 53, in: window))
        #expect(!icon.popover.isOpen)
        try await icon.isGone()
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

        print("LOOK window \(window.frame), content \(content.frame), safe \(content.safeAreaRect)")
        print(
            "LOOK can be key \(window.canBecomeKey), can be main \(window.canBecomeMain), mask \(window.styleMask.rawValue)"
        )
        for _ in 0..<20 where !window.isKeyWindow { try await Task.sleep(for: .milliseconds(100)) }
        print(
            "LOOK key \(window.isKeyWindow), active \(NSApplication.shared.isActive), open \(icon.popover.isOpen)"
        )
        let plain = NSPopover()
        plain.contentViewController = NSViewController()
        plain.contentViewController?.view = NSView(
            frame: CGRect(x: 0, y: 0, width: 320, height: 247))
        plain.contentSize = CGSize(width: 320, height: 247)
        plain.animates = false
        plain.show(relativeTo: icon.button.bounds, of: icon.button, preferredEdge: .minY)
        let other = plain.contentViewController?.view.window
        print(
            "LOOK plain \(String(describing: other?.frame)), its content \(String(describing: plain.contentViewController?.view.frame))"
        )
        plain.close()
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
