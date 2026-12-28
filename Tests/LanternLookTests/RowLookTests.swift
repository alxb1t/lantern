import Testing

@testable import LanternLook

/// `docs/design/SPEC.md`, section 10, *Row*.
@Test func aRowHasTheFillOfItsState() {
    #expect(RowLook().fill == nil)
    #expect(RowLook(isHovered: true).fill == .fillHover)
    #expect(RowLook(isHovered: true, isPressed: true).fill == .fillPressed)
    #expect(RowLook(isFocused: true).fill == nil)
    // A row that is chosen or opened stays so under the pointer.
    #expect(RowLook(isSelected: true, isHovered: true, isPressed: true).fill == .fillSelected)
}

@Test func theControlsOfARowAppearWithThePointerOrTheKeyboard() {
    #expect(!RowLook().showsControls)
    #expect(RowLook(isHovered: true).showsControls)
    #expect(RowLook(isPressed: true).showsControls)
    #expect(RowLook(isFocused: true).showsControls)
    #expect(RowLook(isSelected: true).showsControls)
    // Such as *Open System Settings*, which is all that its row is for.
    #expect(RowLook(keepsControls: true).showsControls)
}

@Test func aRowThatWaitsIsSoftAndAnswersNothing() {
    let waits = RowLook(isHovered: true, isPressed: true, isEnabled: false)
    #expect(waits.text == .textSecondary)
    #expect(waits.fill == nil)
    #expect(!waits.showsControls)
    #expect(RowLook().text == .textPrimary)
}

@Test func aRowHasRoomForAChartAndForOneLineUnderTheName() {
    #expect(RowLook.height() == 28)
    #expect(RowLook.height(hasChart: true) == 32)
    // The line is 16 high, with 6 below it.
    #expect(RowLook.height(hasLine: true) == 50)
}

/// The slot at the right that a later version may fill.
@Test func theReservedSlotOfARowIsThatOfTheDesign() {
    #expect(RowLook.slot.width == 116)
    #expect(RowLook.slot.height == 20)
}
