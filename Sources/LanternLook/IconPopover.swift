import AppKit
import LanternKit
import SwiftUI

/// The popover under the icon. While it is closed it draws nothing and asks for nothing.
///
/// It opens and closes itself, and leaves none of it to `NSPopover`: that would close at the press of the button on the
/// icon, and the click that ends that press would open it again.
@MainActor
final class IconPopover: NSObject, NSPopoverDelegate {
    private let engine: AppEngine
    private let open: (Destination) -> Void
    private let quit: () -> Void
    /// Whether a window of the app takes the keys when the popover is put away.
    private let hasWindow: @MainActor () -> Bool
    /// Whether the app is hidden.
    private let isHidden: @MainActor () -> Bool
    private let giveBack: @MainActor () -> Void

    private let popover = NSPopover()
    /// What it is under.
    private weak var icon: NSView?
    /// Follows the engine, from the click that opens it to the end.
    private var following: Task<Void, Never>?
    /// Nothing until there is something to show.
    private var model: PopoverModel?
    /// Sees the clicks in other apps.
    private var clicksOutside: Any?
    /// Sees macOS go from light to dark and back, while it is open.
    private var appearanceWatch: NSKeyValueObservation?
    /// The app was hidden when the popover opened, and is on the screen again for the popover alone.
    private var wasHidden = false

    /// `giveBack` gives the keyboard back to the app that had it: to hide the app does that, and the lantern stays in the menu
    /// bar. It does not ask first whether Lantern is the active app, for that is so only a little after `show` has asked for it.
    /// A test says so only. `isHidden` is asked as the popover opens, before it brings the app back: a test says that too.
    init(
        engine: AppEngine, open: @escaping (Destination) -> Void, quit: @escaping () -> Void,
        hasWindow: @escaping @MainActor () -> Bool = { false },
        isHidden: @escaping @MainActor () -> Bool = { NSApplication.shared.isHidden },
        giveBack: @escaping @MainActor () -> Void = { NSApplication.shared.hide(nil) }
    ) {
        self.engine = engine
        self.open = open
        self.quit = quit
        self.hasWindow = hasWindow
        self.isHidden = isHidden
        self.giveBack = giveBack
        super.init()
        popover.behavior = .applicationDefined
        // Its own ground also lies under the arrow. So the size is that with the room for one, at each side.
        popover.hasFullSizeContent = true
        popover.contentSize = PopoverView.size.with(
            NSEdgeInsets(top: 13, left: 13, bottom: 13, right: 13))
        popover.delegate = self
    }

    var isOpen: Bool { following != nil }
    /// Its window, for a test.
    var window: NSWindow? { popover.contentViewController?.view.window }

    /// Opens it under this view, or closes it.
    func toggle(under icon: NSView) {
        guard !isOpen else { return close(.putAway) }
        self.icon = icon
        following = Task { await engine.followPopover { self.show($0) } }
    }

    func close(_ end: PopoverEnd = .other) {
        guard isOpen else { return }
        following?.cancel()
        following = nil
        model = nil
        if let clicksOutside { NSEvent.removeMonitor(clicksOutside) }
        clicksOutside = nil
        appearanceWatch = nil
        NotificationCenter.default.removeObserver(
            self, name: NSWindow.didResignKeyNotification, object: nil)
        (icon as? NSButton)?.highlight(false)
        popover.close()
        giveKeyboardBack(after: end)
    }

    /// Also for the menu of the icon, once it is gone: it was put away too.
    func giveKeyboardBack(after end: PopoverEnd = .putAway) {
        // That the app was hidden holds for the one opening: whatever comes next finds the app as this end leaves it.
        let wasHidden = self.wasHidden
        self.wasHidden = false
        if end.givesKeyboardBack(hasWindow: hasWindow(), wasHidden: wasHidden) { giveBack() }
    }

    /// It has gone from the screen, after `close` or by macOS. By then a click may have opened it again.
    func popoverDidClose(_ notification: Notification) {
        guard !popover.isShown else { return }
        if model != nil { close() }
        popover.contentViewController = nil
    }

    private func show(_ content: PopoverContent) {
        if let model {
            model.content = content
            return
        }
        guard isOpen, let icon else { return }
        let model = PopoverModel(
            content, open: open, close: { [weak self] in self?.close() },
            dismiss: { [weak self] in self?.close(.putAway) }, quit: quit)
        self.model = model
        let screen = NSHostingView(rootView: OpenPopoverView(model: model))
        screen.sizingOptions = []
        screen.frame = CGRect(origin: .zero, size: PopoverView.size)
        let keys = KeyView(screen) { model.take($0) }
        let controller = NSViewController()
        controller.view = keys
        popover.contentViewController = controller
        // By itself it takes the appearance of the menu bar, which goes by the picture on the desktop. So it is given that of
        // the app, at once and each time that it changes.
        appearanceWatch = NSApplication.shared.observe(\.effectiveAppearance, options: [.initial]) {
            [weak self] _, _ in
            guard let self else { return }
            MainActor.assumeIsolated {
                self.popover.appearance = NSApplication.shared.effectiveAppearance
            }
        }

        // The keys go to the window in front, and that is one of the app that is active. It was hidden when it gave the keyboard
        // back the last time. Or the user has hidden it, with its window open: that window comes back with the app, so
        // what was so is noted first.
        wasHidden = isHidden()
        NSApplication.shared.unhideWithoutActivation()
        NSApplication.shared.activate()
        popover.show(relativeTo: icon.bounds, of: icon, preferredEdge: .minY)
        // Another macOS may have an arrow of another size.
        let size = PopoverView.size.with(keys.safeAreaInsets)
        if popover.contentSize != size { popover.contentSize = size }
        (icon as? NSButton)?.highlight(true)
        if let window {
            window.makeKey()
            window.makeFirstResponder(keys)
            NotificationCenter.default.addObserver(
                self, selector: #selector(somethingElseIsInFront),
                name: NSWindow.didResignKeyNotification, object: window)
        }
        clicksOutside = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.somethingElseIsInFront() }
        }
    }

    /// A press on the icon is left to the click that it ends with.
    @objc private func somethingElseIsInFront() {
        guard NSEvent.pressedMouseButtons == 0 || !isPointerOnIcon else { return }
        close()
    }

    private var isPointerOnIcon: Bool {
        guard let icon, let window = icon.window else { return false }
        return window.convertToScreen(icon.convert(icon.bounds, to: nil))
            .contains(NSEvent.mouseLocation)
    }
}

extension CGSize {
    fileprivate func with(_ insets: NSEdgeInsets) -> CGSize {
        CGSize(
            width: width + insets.left + insets.right, height: height + insets.top + insets.bottom)
    }
}
