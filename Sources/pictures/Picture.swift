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
    /// The settings sheet over the window, when there is one.
    private var sheet: (view: AnyView, height: Double)?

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
    static func ofWindow<Screen: View>(
        _ name: String, width: Double = 760, height: Double, _ view: Screen
    ) -> [Picture] {
        inBoth(name, width: width, height: height) { _ in view }.map { picture in
            var picture = picture
            picture.isWindow = true
            return picture
        }
    }

    /// How far below the top of the window a sheet stands, as in the frames.
    private static let sheetTop = 48.0

    /// The window with a sheet over it, as the frames of the settings have it. In the app macOS dims the window, and
    /// draws the corners, the outline and the shadow of the sheet. A window that is never shown gets none of them, so the
    /// dimming and the corner are those of the frames, drawn here, and there is no outline and no shadow.
    static func ofSheet<Sheet: View>(
        _ name: String, sheetHeight: Double, under window: WindowView,
        @ViewBuilder _ sheet: () -> Sheet
    ) -> [Picture] {
        let view = AnyView(sheet())
        // Those of the frames are 520 high. A sheet that reaches further has a higher one, to be seen whole.
        let height = max(520, sheetTop + sheetHeight + 8)
        return ofWindow(name, height: height, window).map { picture in
            var picture = picture
            picture.sheet = (view, sheetHeight)
            return picture
        }
    }

    /// What the view is drawn as, with its sheet when it has one.
    func draw() throws -> Data {
        let under = try drawn()
        guard let sheet else { return under }
        let over = Picture(
            name: name, size: NSSize(width: 420, height: sheet.height), isDark: isDark,
            view: sheet.view)
        let window = try image(of: under, size: size)
        let front = try image(of: over.drawn(), size: over.size)
        let both = ZStack(alignment: .topLeading) {
            Image(nsImage: window)
            Color.black.opacity(isDark ? 0.45 : 0.22)
            Image(nsImage: front)
                .clipShape(
                    RoundedRectangle(
                        cornerRadius: Dimension.radiusPopover.points, style: .circular)
                )
                .offset(x: 170, y: Self.sheetTop)
        }
        .frame(width: size.width, height: size.height)
        return try Picture(name: name, size: size, isDark: isDark, view: AnyView(both)).drawn()
    }

    private func image(of png: Data, size: NSSize) throws -> NSImage {
        guard let picture = NSImage(data: png) else { throw NotDrawn() }
        picture.size = size
        return picture
    }

    /// Hosts the view in a window that is never shown, and gives what it draws there, with two pixels a point, as a PNG.
    private func drawn() throws -> Data {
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
