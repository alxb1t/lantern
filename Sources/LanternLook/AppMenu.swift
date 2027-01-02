import AppKit
import LanternKit

/// The menu bar of the app. macOS shows it while the icon of the app is in the Dock, which is while the window is open
/// (plan 09, D14). An app without an icon there shows none, but the keys of its entries work while one of its windows
/// is in front.
@MainActor
package final class AppMenu: NSObject {
    package let menu = NSMenu()
    private let open: (Destination) -> Void
    private let quit: () -> Void

    package init(open: @escaping (Destination) -> Void, quit: @escaping () -> Void) {
        self.open = open
        self.quit = quit
        super.init()
        let app = add(Lantern.name)
        add("Settings…", #selector(openSettings), ",", to: app)
        add("Quit \(Lantern.name)", #selector(quitLantern), "q", to: app)
        let views = add("View")
        for (place, view) in Topic.allCases.enumerated() {
            add(view.name, #selector(openView), "\(place + 1)", to: views).tag = place
        }
        let window = add("Window")
        // These two are for the window in front, which answers them itself.
        add("Close", #selector(NSWindow.performClose), "w", to: window).target = nil
        add("Minimize", #selector(NSWindow.performMiniaturize), "m", to: window).target = nil
    }

    private func add(_ title: String) -> NSMenu {
        let part = NSMenu(title: title)
        menu.addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = part
        return part
    }

    @discardableResult
    private func add(
        _ title: String, _ action: Selector, _ key: String, to part: NSMenu
    ) -> NSMenuItem {
        let entry = part.addItem(withTitle: title, action: action, keyEquivalent: key)
        entry.target = self
        return entry
    }

    @objc private func openSettings() { open(.settings) }
    @objc private func quitLantern() { quit() }
    @objc private func openView(_ entry: NSMenuItem) { open(.view(Topic.allCases[entry.tag])) }
}
