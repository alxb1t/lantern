import AppKit
import LanternKit
import SwiftUI

/// The window of the app as macOS has it: without a title bar, and with its three buttons where the design puts them. It says
/// nothing of when it opens.
open class MainWindow: NSWindow {
    /// The place of the first of the three buttons, from the left and from the top.
    static let buttonsAt = CGPoint(x: 18, y: 18)
    static let least = CGSize(
        width: Dimension.windowMinimumWidth.points, height: Dimension.windowMinimumHeight.points)

    /// How far each button stands from the first. That is left as macOS has it.
    private var distances: [CGFloat] = []

    public init(_ view: some View) {
        super.init(
            contentRect: CGRect(
                x: 0, y: 0, width: Dimension.windowDefaultWidth.points,
                height: Dimension.windowDefaultHeight.points),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        // VoiceOver and Mission Control name it so. It is not drawn.
        title = Lantern.name
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        titlebarSeparatorStyle = .none
        tabbingMode = .disallowed
        isReleasedWhenClosed = false
        // The app keeps the place of the window itself, in its own folder.
        isRestorable = false
        let content = NSHostingView(rootView: view)
        content.sizingOptions = []
        content.safeAreaRegions = []
        contentView = content
        // After the content: the smallest size is the window's once its content is there (plan 10, D14).
        contentMinSize = Self.least
        keepButtonsInPlace()
    }

    /// SwiftUI sets the smallest size to nothing in a turn after the window is first on the screen, also with no sizing
    /// options: seen on GitHub's Mac (plan 10, F5). So the window takes none below its own.
    open override var contentMinSize: NSSize {
        get { super.contentMinSize }
        set { super.contentMinSize = Self.held(newValue, to: Self.least) }
    }

    open override var minSize: NSSize {
        get { super.minSize }
        set { super.minSize = Self.held(newValue, to: Self.leastFrame(of: self)) }
    }

    /// The frame of this window when its content has the smallest size.
    static func leastFrame(of window: NSWindow) -> NSSize {
        window.frameRect(forContentRect: CGRect(origin: .zero, size: least)).size
    }

    /// The size, with each side that is shorter than that of `least` brought up to it.
    static func held(_ size: NSSize, to least: CGSize) -> NSSize {
        NSSize(width: max(size.width, least.width), height: max(size.height, least.height))
    }

    /// Tab goes to the next stop of the keyboard and Shift-Tab to the one before. macOS did not do it by itself where this was tried,
    /// in a window without the focus of the app; here it always works. Where text is written the key is left to it.
    open override func sendEvent(_ event: NSEvent) {
        guard event.type == .keyDown, !(firstResponder is NSText),
            event.modifierFlags.isDisjoint(with: [.command, .control, .option])
        else { return super.sendEvent(event) }
        switch event.specialKey {
        case .tab: selectNextKeyView(nil)
        case .backTab: selectPreviousKeyView(nil)
        default: super.sendEvent(event)
        }
    }

    open override func layoutIfNeeded() {
        super.layoutIfNeeded()
        placeButtons()
    }

    /// Whether macOS shows it over the whole screen, or is on the way there or back.
    var isFullScreen: Bool { styleMask.contains(.fullScreen) }

    var buttons: [NSButton] {
        let kinds: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]
        return kinds.compactMap { standardWindowButton($0) }
    }

    /// macOS puts the buttons back each time that it lays out its title bar. It says so of most of the views that it moves,
    /// but not of all: so they are also placed after each layout, before anything is drawn.
    private func keepButtonsInPlace() {
        let first = buttons.first
        distances = buttons.map { $0.frame.minX - (first?.frame.minX ?? 0) }
        let bar = first?.superview
        var views: [NSView] = buttons
        views += [bar, bar?.superview].compactMap(\.self)
        for view in views {
            view.postsFrameChangedNotifications = true
            NotificationCenter.default.addObserver(
                self, selector: #selector(placeButtons), name: NSView.frameDidChangeNotification,
                object: view)
        }
        for name in [NSWindow.didResizeNotification, NSWindow.didExitFullScreenNotification] {
            NotificationCenter.default.addObserver(
                self, selector: #selector(placeButtons), name: name, object: self)
        }
        placeButtons()
    }

    /// Over the whole screen the title bar comes down from the top with the menu bar, and is left as it is.
    @objc private func placeButtons() {
        guard !isFullScreen, let frame = contentView?.superview else { return }
        for (button, distance) in zip(buttons, distances) {
            guard let bar = button.superview else { continue }
            let size = button.frame.size
            let top = Self.buttonsAt.y
            let place = CGRect(
                origin: CGPoint(
                    x: Self.buttonsAt.x + distance,
                    y: frame.isFlipped ? top : frame.bounds.maxY - top - size.height), size: size)
            let origin = bar.convert(place, from: frame).origin
            // A place that is right already is not set again: that would tell of a change without end.
            if hypot(origin.x - button.frame.minX, origin.y - button.frame.minY) > 0.01 {
                button.setFrameOrigin(origin)
            }
        }
    }
}
