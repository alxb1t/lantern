import AppKit
import LanternKit
import LanternPretend
import SwiftUI
import Testing

@testable import LanternLook

@MainActor
@Test(arguments: PopoverScene.allCases)
func thePopoverHasTheSizeOfItsFrame(scene: PopoverScene) {
    let screen = NSHostingView(rootView: PopoverView(PopoverContent(scene.overview)))
    #expect(screen.fittingSize == CGSize(width: 320, height: 247))
    #expect(PopoverView.size == screen.fittingSize)
}

/// The key that this press of a button is, as AppKit writes it.
@MainActor
private func press(
    _ characters: String, code: UInt16 = 0, _ held: NSEvent.ModifierFlags = []
) throws -> NSEvent {
    try #require(
        NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: held, timestamp: 0, windowNumber: 0,
            context: nil, characters: characters, charactersIgnoringModifiers: characters,
            isARepeat: false, keyCode: code))
}

private let arrow: NSEvent.ModifierFlags = [.numericPad, .function]

@MainActor
@Test func thePopoverTakesItsKeysAndNoOthers() throws {
    var taken: [PopoverKey] = []
    let keys = KeyView(NSView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))) {
        taken.append($0)
    }
    #expect(keys.acceptsFirstResponder)

    keys.keyDown(with: try press("\u{F700}", code: 126, arrow))
    keys.keyDown(with: try press("\u{F701}", code: 125, arrow))
    keys.keyDown(with: try press("\t", code: 48))
    keys.keyDown(with: try press("\u{19}", code: 48, .shift))
    keys.keyDown(with: try press("\r", code: 36))
    keys.keyDown(with: try press(" ", code: 49))
    keys.keyDown(with: try press("\u{1B}", code: 53))
    #expect(taken == [.up, .down, .next, .back, .press, .press, .close])

    #expect(keys.performKeyEquivalent(with: try press("q", code: 12, .command)))
    #expect(taken.last == .quit)

    #expect(try !keys.performKeyEquivalent(with: press("w", code: 13, .command)))
    #expect(try PopoverKey(press("q", code: 12)) == nil)
    #expect(try PopoverKey(press("\u{F701}", code: 125, [arrow, .command])) == nil)
}
