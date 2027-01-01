import AppKit
import LanternKit
import LanternPretend
import SwiftUI
import Testing

@testable import LanternLook

// The window as macOS lays it out. It is never shown.

@MainActor
private func window(_ scene: PopoverScene = .normal) -> MainWindow {
    MainWindow(
        WindowView(WindowContent(scene.overview, clock: PopoverScene.clock), view: .load))
}

/// The places of the three buttons, from the top left of the window.
@MainActor
func buttons(of window: NSWindow) throws -> [CGRect] {
    let frame = try #require(window.contentView?.superview)
    let kinds: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]
    return try kinds.map { kind in
        let button = try #require(window.standardWindowButton(kind))
        let place = button.convert(button.bounds, to: frame)
        return CGRect(
            x: place.minX, y: frame.bounds.height - place.maxY, width: place.width,
            height: place.height)
    }
}

/// Test 8 of the design's section 14.
@MainActor
@Test func theThreeButtonsStandOnTheSidebar18PointsFromTheTop() throws {
    let window = window()
    func check(_ after: Comment) throws {
        window.layoutIfNeeded()
        let places = try buttons(of: window)
        #expect(places.map(\.minY) == [18, 18, 18], after)
        #expect(places.first?.minX == 18, after)
        #expect(places.allSatisfy { $0.maxX < Dimension.sidebarWidth.points }, after)
        // Each beside the other, and not cut off by what macOS has round them.
        #expect(zip(places, places.dropFirst()).allSatisfy { $0.maxX < $1.minX }, after)
        let frame = try #require(window.contentView?.superview)
        for button in window.buttons {
            for (x, y) in [(0.5, 0.5), (0.5, 0.05), (0.5, 0.95)] {
                let point = button.convert(
                    CGPoint(x: button.bounds.width * x, y: button.bounds.height * y), to: frame)
                #expect(frame.hitTest(frame.convert(point, to: frame.superview)) === button, after)
            }
        }
    }
    try check("at the start")
    for size in [CGSize(width: 900, height: 700), CGSize(width: 680, height: 440)] {
        window.setContentSize(size)
        try check("after a resize")
    }
    window.setFrame(CGRect(x: 40, y: 60, width: 800, height: 600), display: true)
    try check("after a move")
    // macOS puts them back itself, as after the whole screen.
    for button in window.buttons { button.setFrameOrigin(CGPoint(x: button.frame.minX - 9, y: 9)) }
    try check("after macOS has laid them out")
    window.styleMask.remove(.resizable)
    window.styleMask.insert(.resizable)
    try check("after a new frame")
}

@MainActor
@Test func theWindowHasItsSizesAndNoTitleBar() {
    let window = window()
    #expect(window.frame.size == CGSize(width: 760, height: 520))
    #expect(window.contentLayoutRect.height < window.frame.height)
    #expect(window.contentView?.frame.size == window.frame.size)
    // macOS holds the user to it at a drag.
    #expect(window.contentMinSize == CGSize(width: 680, height: 440))
    #expect(window.minSize == CGSize(width: 680, height: 440))
    #expect(!window.isRestorable)
    #expect(window.frameAutosaveName == "")
    #expect(window.title == "Lantern")
}

/// macOS saves nothing of the settings sheet for the app (plan 11, R2-1).
@MainActor
@Test func theSettingsSheetIsNotRestored() {
    let sheet = SettingsSheet(EmptyView(), height: 300) {}
    #expect(!sheet.isRestorable)
}

/// A control that an iteration puts into the header is not covered by what is left of the title bar.
@MainActor
@Test func theHeaderLeavesTheClicksToItsControls() throws {
    let window = window()
    let content = try #require(window.contentView)
    let frame = try #require(content.superview)
    let button = NSButton(title: "Rescan", target: nil, action: nil)
    let bounds = content.bounds
    button.frame = CGRect(
        x: 660, y: content.isFlipped ? 12 : bounds.maxY - 36, width: 80, height: 24)
    content.addSubview(button)
    window.layoutIfNeeded()

    for y in [0.1, 0.5, 0.9] {
        let point = button.convert(CGPoint(x: 40, y: button.bounds.height * y), to: nil)
        #expect(frame.hitTest(point) === button)
    }
}

/// What a frame has on flat ground, by pixel.
@MainActor
@Test(arguments: [true, false])
func theGroundsAreThoseOfTheDesign(isDark: Bool) throws {
    let window = window()
    window.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
    let content = try #require(window.contentView)
    window.layoutIfNeeded()
    // In the colours of the design, and not in those of the screen that this Mac has.
    let picture = try #require(
        NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 760, pixelsHigh: 520, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .calibratedRGB,
            bytesPerRow: 0, bitsPerPixel: 0)?.retagging(with: .sRGB))
    content.cacheDisplay(in: content.bounds, to: picture)

    func expect(_ token: ColourToken, x: Int, y: Int) {
        let value = isDark ? token.dark : token.light
        var pixel = [0, 0, 0, 0]
        picture.getPixel(&pixel, atX: x, y: y)
        for (part, shift) in zip(pixel, [UInt32(16), 8, 0]) {
            #expect(abs(part - Int((value >> shift) & 0xFF)) < 3, "\(token) at \(x), \(y)")
        }
    }
    expect(.groundSidebar, x: 60, y: 300)
    expect(.groundSidebar, x: 3, y: 60)
    expect(.lineHair, x: 155, y: 300)
    expect(.groundSkyTop, x: 400, y: 1)
    expect(.groundSkyBottom, x: 400, y: 518)
    // The view that is chosen.
    expect(.fillSelected, x: 12, y: 66)
    expect(.fillSelected, x: 142, y: 66)
}

extension OnScreen.LanternWindowTests {
    /// macOS holds the user to the smallest size at a drag, also once the window was ordered and laid out (plan 10, D14).
    @Test(.timeLimit(.minutes(1)))
    func aWindowThatWasShownKeepsItsSmallestSize() async throws {
        keepTheTestsGoing()
        NSApplication.shared.setActivationPolicy(.accessory)
        let window = window()
        defer { window.close() }
        NSApplication.shared.activate()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        window.layoutIfNeeded()
        // SwiftUI takes the size away a turn later. A slower Mac can not turn this red.
        try await Task.sleep(for: .milliseconds(500))

        #expect(window.contentMinSize == CGSize(width: 680, height: 440))
        #expect(window.minSize == CGSize(width: 680, height: 440))
    }
}
