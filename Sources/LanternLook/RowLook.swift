/// How a row of a list looks in each of its states: `docs/design/SPEC.md`, section 10, *Row*.
struct RowLook: Equatable {
    let fill: ColourToken?
    /// That of all on it that does not name a colour of its own.
    let text: ColourToken

    /// A row that is not enabled waits, for the scan. The keyboard gives a row no fill: the row draws its ring.
    init(
        isSelected: Bool = false, isHovered: Bool = false, isPressed: Bool = false,
        isFocused: Bool = false, isEnabled: Bool = true
    ) {
        fill =
            isSelected
            ? .fillSelected
            : !isEnabled ? nil : isPressed ? .fillPressed : isHovered ? .fillHover : nil
        text = isEnabled ? .textPrimary : .textSecondary
    }

    /// How far the ground of a row that can be pressed reaches out at each side.
    static let reach = Space.four.points

    /// How far it reaches out at the right, where there is so much room.
    static func reach(in room: Double) -> Double { min(reach, room) }

    /// With the hairline. A row with a day chart is higher.
    static func height(hasChart: Bool = false) -> Double {
        (hasChart ? Dimension.rowHeightChart : .rowHeight).points
    }
}
