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

@Test func aRowThatWaitsIsSoftAndAnswersNothing() {
    let waits = RowLook(isHovered: true, isPressed: true, isEnabled: false)
    #expect(waits.text == .textSecondary)
    #expect(waits.fill == nil)
    #expect(RowLook().text == .textPrimary)
}

@Test func aRowHasRoomForAChart() {
    #expect(RowLook.height() == 28)
    #expect(RowLook.height(hasChart: true) == 32)
}

/// The ground of a row that can be pressed reaches out at the right no further than there is room.
@Test func aRowReachesOutNoFurtherThanThereIsRoom() {
    #expect(RowLook.reach(in: 20) == 8)
    #expect(RowLook.reach(in: .infinity) == 8)
    #expect(RowLook.reach(in: 3) == 3)
}
