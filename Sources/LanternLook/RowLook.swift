/// How a row of a list looks in each of its states: `docs/design/SPEC.md`, section 10, *Row*.
struct RowLook: Equatable {
    let fill: ColourToken?
    /// That of all on it that does not name a colour of its own.
    let text: ColourToken
    /// Whether what can be pressed at its right is there.
    let showsControls: Bool

    /// A row that is not enabled waits, for the scan. With `keepsControls` they are there without the pointer too.
    init(
        isSelected: Bool = false, isHovered: Bool = false, isPressed: Bool = false,
        isFocused: Bool = false, isEnabled: Bool = true, keepsControls: Bool = false
    ) {
        fill =
            isSelected
            ? .fillSelected
            : !isEnabled ? nil : isPressed ? .fillPressed : isHovered ? .fillHover : nil
        text = isEnabled ? .textPrimary : .textSecondary
        showsControls =
            keepsControls
            || (isEnabled && (isSelected || isHovered || isPressed || isFocused))
    }

    /// The room at the right of a row for one control. A later version may fill it, so it is there in every row.
    static let slot = (
        width: Dimension.rowReservedControlWidth.points,
        height: Dimension.rowReservedControlHeight.points
    )

    /// How far the ground of a flush row that can be pressed reaches out at each side.
    static let reach = Space.four.points

    /// How far it reaches out at the right, where there is so much room.
    static func reach(in room: Double) -> Double { min(reach, room) }

    /// Below the line under the name.
    static let belowLine = 6.0

    /// With the hairline. A row with a day chart is higher, and one with a line under its name higher again.
    static func height(hasChart: Bool = false, hasLine: Bool = false) -> Double {
        (hasChart ? Dimension.rowHeightChart : .rowHeight).points
            + (hasLine ? Dimension.rowReservedLine.points + belowLine : 0)
    }
}
