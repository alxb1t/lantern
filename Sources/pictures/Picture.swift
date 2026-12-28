import AppKit
import LanternLook
import SwiftUI

/// A screen to be drawn, in one appearance.
@MainActor
struct Picture {
    /// That of the frame: `popover-normal.dark`.
    let name: String
    private let size: NSSize
    private let isDark: Bool
    private let view: AnyView
    /// Whether it is that of the window, with its three buttons.
    private var isWindow = false

    struct NotDrawn: Error {}

    /// The dark one and the light one. The size is that of the frame, in points.
    static func inBoth<Screen: View>(
        _ name: String, width: Double, height: Double, @ViewBuilder _ view: (Bool) -> Screen
    ) -> [Picture] {
        [true, false].map { isDark in
            Picture(
                name: "\(name).\(isDark ? "dark" : "light")",
                size: NSSize(width: width, height: height), isDark: isDark,
                view: AnyView(view(isDark).frame(width: width, height: height)))
        }
    }

    /// The window of the app, in both. It is as wide as it opens if no other width is given, and as high as its frame.
    static func ofWindow(
        _ name: String, width: Double = 760, height: Double, _ view: WindowView
    ) -> [Picture] {
        inBoth(name, width: width, height: height) { _ in view }.map { picture in
            var picture = picture
            picture.isWindow = true
            return picture
        }
    }

    /// Hosts the view in a window that is never shown, and gives what it draws there, with two pixels a point, as a PNG.
    func draw() throws -> Data {
        let window: NSWindow =
            isWindow ? SharpMainWindow(view) : SharpWindow(view, size: size)
        window.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        if isWindow { window.setContentSize(size) }
        // The buttons stand beside the content, in the frame that macOS has round it.
        guard let content = isWindow ? window.contentView?.superview : window.contentView else {
            throw NotDrawn()
        }

        // SwiftUI may need some turns to put all in its place: it is done when a turn changes nothing.
        var last: Data?
        for _ in 0..<50 {
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
            let next = try png(of: content)
            if next == last { return next }
            last = next
        }
        throw NotDrawn()
    }

    private func png(of view: NSView) throws -> Data {
        view.layoutSubtreeIfNeeded()
        guard
            let blank = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: Int(size.width * SharpWindow.scale),
                pixelsHigh: Int(size.height * SharpWindow.scale), bitsPerSample: 8,
                samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .calibratedRGB, bytesPerRow: 0, bitsPerPixel: 0),
            let picture = blank.retagging(with: .sRGB)
        else { throw NotDrawn() }
        picture.size = size
        view.cacheDisplay(in: view.bounds, to: picture)
        guard let data = picture.representation(using: .png, properties: [:]) else {
            throw NotDrawn()
        }
        return data
    }
}

/// A window that draws as on a sharp screen, also on a Mac that has none, such as GitHub's.
private final class SharpWindow: NSWindow {
    static let scale = 2.0
    override var backingScaleFactor: CGFloat { Self.scale }

    convenience init(_ view: some View, size: NSSize) {
        self.init(
            contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless,
            backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        contentView = NSHostingView(rootView: view)
    }
}

private final class SharpMainWindow: MainWindow {
    override var backingScaleFactor: CGFloat { SharpWindow.scale }
}
