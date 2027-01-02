import AppKit
import LanternKit

/// The lantern in the menu bar. A click does what it is made for; a right-click, or one with Control, shows the menu.
@MainActor
package final class StatusIcon: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu: IconMenu
    private let click: (NSView) -> Void
    private let willShowMenu: () -> Void
    private let didShowMenu: () -> Void

    /// `click` is given the button, for what opens under it.
    package init(
        click: @escaping (NSView) -> Void, willShowMenu: @escaping () -> Void,
        didShowMenu: @escaping () -> Void = {},
        open: @escaping () -> Void, quit: @escaping () -> Void
    ) {
        self.click = click
        self.willShowMenu = willShowMenu
        self.didShowMenu = didShowMenu
        menu = IconMenu(open: open, quit: quit)
        super.init()
        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    package func show(_ icon: MenuBarIcon) {
        item.button?.show(icon)
    }

    /// What stands in the menu bar, for a test.
    var button: NSStatusBarButton? { item.button }

    @objc private func clicked() {
        guard let button = item.button else { return }
        guard let event = NSApplication.shared.currentEvent, event.asksForMenu else {
            return click(button)
        }
        willShowMenu()
        // An item that has a menu shows it at every click, so it has one only for this click. It is shown until the
        // user is done with it.
        item.menu = menu.menu
        button.performClick(nil)
        item.menu = nil
        didShowMenu()
    }
}

extension NSButton {
    func show(_ icon: MenuBarIcon) {
        image = .lantern(icon)
        setAccessibilityLabel(icon.label)
    }
}

extension NSEvent {
    /// Whether it is a click that asks for a menu.
    var asksForMenu: Bool {
        type == .rightMouseUp || (type == .leftMouseUp && modifierFlags.contains(.control))
    }
}

/// The menu of the icon: the one way to quit without a window (plan 02, D1). It is the system's own, with no design.
@MainActor
final class IconMenu: NSObject {
    let menu = NSMenu()
    private let open: () -> Void
    private let quit: () -> Void

    init(open: @escaping () -> Void, quit: @escaping () -> Void) {
        self.open = open
        self.quit = quit
        super.init()
        menu.autoenablesItems = false
        add("Open \(Lantern.name)", #selector(openLantern))
        add("Quit \(Lantern.name)", #selector(quitLantern))
    }

    private func add(_ title: String, _ action: Selector) {
        menu.addItem(withTitle: title, action: action, keyEquivalent: "").target = self
    }

    @objc private func openLantern() { open() }
    @objc private func quitLantern() { quit() }
}
