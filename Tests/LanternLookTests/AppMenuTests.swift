import AppKit
import LanternKit
import Testing

@testable import LanternLook

@MainActor
private func press(_ key: String) throws -> NSEvent {
    try #require(
        NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0, windowNumber: 0,
            context: nil, characters: key, charactersIgnoringModifiers: key, isARepeat: false,
            keyCode: 0))
}

@MainActor
@Test func theKeysOpenTheViewsAndTheSettingsAndQuitLantern() throws {
    _ = NSApplication.shared
    var asked: [String] = []
    let menu = AppMenu(open: { asked.append("\($0)") }, quit: { asked.append("quit") })

    for key in ["1", "2", "3", "4", ",", "q"] {
        #expect(try menu.menu.performKeyEquivalent(with: press(key)))
    }
    #expect(
        asked == Topic.allCases.map { "\(Destination.view($0))" } + [
            "\(Destination.settings)", "quit",
        ])
}

/// The two for the window in front are answered by that window.
@MainActor
@Test func theWindowInFrontIsClosedAndMinimisedByItsKeys() throws {
    let menu = AppMenu(open: { _ in }, quit: {}).menu
    let window = try #require(menu.items.last?.submenu)

    #expect(window.items.map(\.keyEquivalent) == ["w", "m"])
    #expect(
        window.items.map(\.action) == [
            #selector(NSWindow.performClose), #selector(NSWindow.performMiniaturize),
        ])
    #expect(window.items.allSatisfy { $0.target == nil })
}
