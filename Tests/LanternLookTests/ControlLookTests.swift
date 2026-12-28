import Testing

@testable import LanternLook

/// Sections 9 and 10: a filled control takes `control.fill`, never the accent, which is too light in dark.
@Test func theTintOfAControlIsControlFill() {
    #expect(ControlLook.tint == .controlFill)
    #expect(ControlLook.link == .accent)
}

@Test func theSymbolOfASymbolButtonIsStrongInARowUnderThePointer() {
    #expect(ControlLook.symbol(inPointedRow: false) == .textSecondary)
    #expect(ControlLook.symbol(inPointedRow: true) == .textPrimary)
    #expect(ControlLook.symbolSide == 24)
}

/// Sections 10, *Symbols*, and 12.
@Test(arguments: [
    (SymbolAction.settings, "gearshape", "Settings"),
    (.previousPeak, "chevron.left", "Previous peak"),
    (.nextPeak, "chevron.right", "Next peak"),
    (.showInFinder, "folder", "Show in Finder"),
    (.copyPath, "doc.on.doc", "Copy path"),
    (.removeFolder("~/Code"), "minus", "Remove ~/Code"),
])
func aSymbolButtonHasItsSymbolAndItsLabel(action: SymbolAction, symbol: String, label: String) {
    #expect(action.symbol == symbol)
    #expect(action.label == label)
}
