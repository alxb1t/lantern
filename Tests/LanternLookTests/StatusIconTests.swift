import AppKit
import LanternKit
import Testing

@testable import LanternLook
@testable import LanternOutside

@MainActor
@Test func theButtonShowsTheIconAndSaysIt() {
    let button = NSButton()

    button.show(MenuBarIcon(look: .busy))
    #expect(button.image?.isTemplate == true)
    #expect(button.accessibilityLabel() == "Lantern, load busy")

    button.show(MenuBarIcon(look: .noData, isMarked: true))
    #expect(button.accessibilityLabel() == "Lantern, no data yet, warning")
    #expect(button.image?.accessibilityDescription == "Lantern, no data yet, warning")
}

@MainActor
@Test func theMenuOpensLanternAndQuitsIt() {
    // An entry sends what it does through the application.
    _ = NSApplication.shared
    var chosen: [String] = []
    let menu = IconMenu(open: { chosen.append("open") }, quit: { chosen.append("quit") })

    #expect(menu.menu.items.map(\.title) == ["Open Lantern", "Quit Lantern"])
    menu.menu.update()
    #expect(menu.menu.items.allSatisfy { $0.isEnabled })
    menu.menu.performActionForItem(at: 0)
    menu.menu.performActionForItem(at: 1)

    #expect(chosen == ["open", "quit"])
}

@MainActor
@Test(arguments: [
    (NSEvent.EventType.leftMouseUp, NSEvent.ModifierFlags(), false),
    (.leftMouseUp, .control, true), (.leftMouseUp, .command, false),
    (.rightMouseUp, NSEvent.ModifierFlags(), true),
])
func aRightClickAsksForTheMenu(
    type: NSEvent.EventType, keys: NSEvent.ModifierFlags, asks: Bool
) throws {
    let click = try #require(
        NSEvent.mouseEvent(
            with: type, location: .zero, modifierFlags: keys, timestamp: 0, windowNumber: 0,
            context: nil, eventNumber: 0, clickCount: 1, pressure: 1))

    #expect(click.asksForMenu == asks)
}

extension OnScreen {
    @MainActor @Suite struct StatusIconTests {
        /// Plan 09, row 4: macOS colours the icon for its bar, which may be dark over a light app. So the real icon in
        /// the real bar is given no appearance, and does not go with the app from dark to light and back.
        @Test(.timeLimit(.minutes(1)))
        func theIconInTheMenuBarIsNotGivenTheChoiceOfTheApp() async throws {
            NSApplication.shared.setActivationPolicy(.accessory)
            let icon = StatusIcon(click: { _ in }, willShowMenu: {}, open: {}, quit: {})
            icon.show(MenuBarIcon(look: .calm))
            let button = try #require(icon.button)
            // A window of the app, which nobody sees: it says when the app has what was chosen.
            let witness = NSWindow(
                contentRect: CGRect(x: 0, y: 0, width: 10, height: 10), styleMask: .borderless,
                backing: .buffered, defer: true)
            witness.isReleasedWhenClosed = false
            // A choice is saved, so it needs a folder.
            let folder = FileManager.default.temporaryDirectory.appending(
                path: "lantern-test-\(UUID().uuidString)")
            defer { try? FileManager.default.removeItem(at: folder) }
            let chosen = ChosenAppearance(
                MacAppAppearance(), settings: SettingsStore(folder: folder))
            defer { NSApplication.shared.appearance = nil }

            let ofTheApp: [NSAppearance.Name?] = [.darkAqua, .aqua, .darkAqua]
            var ofTheIcon: [NSAppearance.Name?] = []
            for (choice, name) in zip([Appearance.dark, .light, .dark], ofTheApp) {
                try chosen.set(choice)
                try await wait(for: "\(choice) window of the app") {
                    witness.effectiveAppearance.bestMatch(from: lightOrDark) == name
                }

                #expect(button.appearance == nil)
                #expect(button.image?.isTemplate == true)
                ofTheIcon.append(button.effectiveAppearance.bestMatch(from: lightOrDark))
            }

            // macOS may tell the icon of its bar a moment late, once. Twice it changes only with the app.
            #expect(
                ofTheIcon != ofTheApp,
                """
                The icon went with the app. Its window: \(String(describing: button.window)), with \
                \(String(describing: button.window?.appearance?.name.rawValue))
                """)
        }
    }
}
