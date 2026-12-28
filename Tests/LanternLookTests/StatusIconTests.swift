import AppKit
import LanternKit
import Testing

@testable import LanternLook

@MainActor
@Test func theButtonShowsTheIconAndSaysIt() {
    let button = NSButton()

    button.show(MenuBarIcon(look: .busy))
    #expect(button.image?.isTemplate == true)
    #expect(button.accessibilityLabel() == "Lantern, load busy")

    button.show(MenuBarIcon(look: .noData, isMarked: true))
    #expect(button.accessibilityLabel() == "Lantern, no data yet")
}

@MainActor
@Test func theMenuOpensLanternAndQuitsIt() {
    // An entry sends what it does through the application.
    _ = NSApplication.shared
    var chosen: [String] = []
    let menu = IconMenu(open: { chosen.append("open") }, quit: { chosen.append("quit") })

    #expect(menu.menu.items.map(\.title) == ["Open Lantern", "Quit Lantern"])
    menu.menu.performActionForItem(at: 0)
    menu.menu.performActionForItem(at: 1)

    #expect(chosen == ["open", "quit"])
}

@MainActor
@Test func whileThereIsNothingToOpenThatEntryCannotBeChosen() {
    let menu = IconMenu(open: nil, quit: {})
    menu.menu.update()

    #expect(menu.menu.items.map(\.isEnabled) == [false, true])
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
