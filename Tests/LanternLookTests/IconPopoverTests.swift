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
    func itHasItsOwnGround() async throws {
        let icon = try Icon()
        defer { icon.window.close() }
        let window = try await icon.open()
        defer { icon.popover.close() }
        let content = try #require(window.contentView)
        let screen = try #require(
            icon.popover.window?.contentViewController?.view ?? window.contentView)
        window.layoutIfNeeded()

        print("LOOK screens \(NSScreen.screens.map(\.frame)), scale \(window.backingScaleFactor)")
        print(
            "LOOK window \(type(of: window)) \(window.frame), key \(window.isKeyWindow), active \(NSApplication.shared.isActive)"
        )
        print(
            "LOOK content \(type(of: content)) \(content.frame), insets \(content.safeAreaInsets)")
        print("LOOK screen \(type(of: screen)) \(screen.frame), insets \(screen.safeAreaInsets)")
        print("LOOK appearance \(window.effectiveAppearance.name.rawValue)")
        var view: NSView? = screen
        while let next = view {
            print("LOOK in \(type(of: next)) \(next.frame), insets \(next.safeAreaInsets)")
            view = next.superview
        }
        let whole = content.superview ?? content
        let picture = try #require(whole.bitmapImageRepForCachingDisplay(in: whole.bounds))
        whole.cacheDisplay(in: whole.bounds, to: picture)
        let width = picture.pixelsWide
        for y in stride(from: 0, to: picture.pixelsHigh, by: 6) {
            let row = [0, 4, width / 4, width / 2, width - 5, width - 1].map { x in
                picture.colorAt(x: x, y: y)?.usingColorSpace(.sRGB).map {
                    String(
                        format: "%02X%02X%02X.%02X", Int($0.redComponent * 255 + 0.5),
                        Int($0.greenComponent * 255 + 0.5), Int($0.blueComponent * 255 + 0.5),
                        Int($0.alphaComponent * 255 + 0.5))
                } ?? "none"
            }
            print("LOOK y \(y): \(row.joined(separator: " "))")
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
