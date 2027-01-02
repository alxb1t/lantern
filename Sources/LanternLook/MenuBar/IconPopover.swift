import AppKit
import LanternKit
import SwiftUI

/// The popover under the icon. While it is closed it draws nothing and asks for nothing.
///
/// It opens and closes itself, and leaves none of it to `NSPopover`: that would close at the press of the button on the
/// icon, and the click that ends that press would open it again.
@MainActor
package final class IconPopover: NSObject, NSPopoverDelegate {
    private let engine: AppEngine
    private let open: (Destination) -> Void
    private let quit: () -> Void
    /// Whether a window of the app takes the keys when the popover is put away.
    private let hasWindow: @MainActor () -> Bool
    /// Whether the app is hidden.
    private let isHidden: @MainActor () -> Bool
    /// Brings the app back where it was hidden, and makes it the active one.
    private let bringBack: @MainActor () -> Void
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
    /// A test says so only. So it is with `isHidden` and `bringBack`, which the popover calls as it opens, in that order:
    /// a test says in place of macOS that the app is hidden, and that it is so no longer once it is back.
    package init(
        engine: AppEngine, open: @escaping (Destination) -> Void, quit: @escaping () -> Void,
        hasWindow: @escaping @MainActor () -> Bool = { false },
        isHidden: @escaping @MainActor () -> Bool = { NSApplication.shared.isHidden },
        bringBack: @escaping @MainActor () -> Void = { IconPopover.bringRealAppBack() },
        giveBack: @escaping @MainActor () -> Void = { NSApplication.shared.hide(nil) }
    ) {
        self.engine = engine
        self.open = open
        self.quit = quit
        self.hasWindow = hasWindow
        self.isHidden = isHidden
        self.bringBack = bringBack
        self.giveBack = giveBack
        super.init()
        popover.beLanterns()
        popover.delegate = self
    }

    var isOpen: Bool { following != nil }
    /// Its window, for a test.
    var window: NSWindow? { popover.contentViewController?.view.window }

    /// Opens it under this view, or closes it.
    package func toggle(under icon: NSView) {
        guard !isOpen else { return close(.putAway) }
        self.icon = icon
        following = Task { await engine.followPopover { self.show($0) } }
    }

    package func close(_ end: PopoverEnd = .other) {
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
    package func giveKeyboardBack(after end: PopoverEnd = .putAway) {
        // That the app was hidden holds for the one opening: whatever comes next finds the app as this end leaves it.
        let wasHidden = self.wasHidden
        self.wasHidden = false
        if end.givesKeyboardBack(hasWindow: hasWindow(), wasHidden: wasHidden) { giveBack() }
    }

    /// It has gone from the screen, after `close` or by macOS. By then a click may have opened it again.
    package func popoverDidClose(_ notification: Notification) {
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

        bringAppBack()
        popover.show(relativeTo: icon.bounds, of: icon, preferredEdge: .minY)
        popover.fitLanterns(around: keys)
        (icon as? NSButton)?.highlight(true)
        if let window {
            window.makeKey()
            window.makeFirstResponder(keys)
            NotificationCenter.default.addObserver(
                self, selector: #selector(lostTheKeys),
                name: NSWindow.didResignKeyNotification, object: window)
        }
        clicksOutside = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.clickedInAnotherApp() }
        }
    }

    /// The first thing as the popover opens. The keys go to the window in front, and that is one of the app that is
    /// active. It was hidden when it gave the keyboard back the last time. Or the user has hidden it, with its window
    /// open: that window comes back with the app. So what was so is asked first: an app that is back is hidden no longer.
    /// Not private, for a test.
    func bringAppBack() {
        wasHidden = isHidden()
        bringBack()
    }

    /// What `bringBack` does in the app.
    static func bringRealAppBack() {
        NSApplication.shared.unhideWithoutActivation()
        NSApplication.shared.activate()
    }

    /// The monitor of the clicks has seen one. macOS tells such a monitor of no click that goes to Lantern itself, so it
    /// was in another app, and never on a window of ours. Not private, for a test.
    func clickedInAnotherApp() { somethingElseIsInFront(.clickInAnotherApp) }

    /// The window of the popover has lost the keys: to a window of ours, or with the whole app to another one. Which of
    /// the two is not asked, so nothing is hidden. After a click in another app macOS tells of both, and whichever comes
    /// first ends the popover.
    @objc private func lostTheKeys() { somethingElseIsInFront(.other) }

    /// A press on the icon is left to the click that it ends with.
    private func somethingElseIsInFront(_ end: PopoverEnd) {
        guard NSEvent.pressedMouseButtons == 0 || !isPointerOnIcon else { return }
        close(end)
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

extension NSPopover {
    /// The popover as Lantern has it, before it has its content. It opens and closes by the app's word alone.
    package func beLanterns() {
        behavior = .applicationDefined
        // Its own ground also lies under the arrow. So the size is that with the room for one, at each side.
        hasFullSizeContent = true
        contentSize = PopoverView.size.with(NSEdgeInsets(top: 13, left: 13, bottom: 13, right: 13))
    }

    /// Once it is shown, around its content: another macOS may have an arrow of another size.
    package func fitLanterns(around content: NSView) {
        let size = PopoverView.size.with(content.safeAreaInsets)
        if contentSize != size { contentSize = size }
    }
}
