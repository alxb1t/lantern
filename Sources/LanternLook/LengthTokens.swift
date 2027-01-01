/// The steps of the space between two things, in points: `docs/design/SPEC.md`, section 9. A test holds them, and the
/// dimensions below, equal to `docs/design/tokens.json`.
public enum Space: String, CaseIterable, Sendable {
    case one = "space.1"
    case two = "space.2"
    case three = "space.3"
    case four = "space.4"
    case five = "space.5"
    case six = "space.6"
    case seven = "space.7"
    case eight = "space.8"

    public var points: Double {
        switch self {
        case .one: 2
        case .two: 4
        case .three: 6
        case .four: 8
        case .five: 10
        case .six: 12
        case .seven: 16
        case .eight: 20
        }
    }
}

/// The lengths of the parts of a screen, in points. A row of lengths in the design is one case for each here, numbered as
/// they stand there.
public enum Dimension: String, CaseIterable, Sendable {
    case rowHeight = "row.height"
    case rowHeightChart = "row.height.chart"
    case sidebarWidth = "sidebar.width"
    case sidebarItem = "sidebar.item"
    case headerHeight = "header.height"
    case contentPaddingSide = "content.padding.side"
    case contentPaddingBottom = "content.padding.bottom"
    case popoverWidth = "popover.width"
    case popoverPadding = "popover.padding"
    case popoverLine = "popover.line"
    case popoverRow = "popover.row"
    case popoverRowLoad = "popover.row.load"
    case popoverRowGap = "popover.row.gap"
    case windowDefaultWidth = "window.default.0"
    case windowDefaultHeight = "window.default.1"
    case windowMinimumWidth = "window.minimum.0"
    case windowMinimumHeight = "window.minimum.1"
    case settingsWidth = "settings.width"
    case radiusItem = "radius.item"
    case radiusControl = "radius.control"
    case radiusPanel = "radius.panel"
    case panelPaddingLeast = "panel.padding.0"
    case panelGapHealth = "panel.gap.health"
    case healthColumnFirst = "health.columns.0"
    case healthColumnLast = "health.columns.2"
    case healthColumnGap = "health.column.gap"
    case focusRingWidth = "focus.ring.width"
    case focusRingOffset = "focus.ring.offset"

    // No view uses those below. They are held for the design, whose `tokens.json` names them. macOS draws the corners
    // of the popover and of the sheet; only `make pictures` reads the radius. The panels take the least of the design's
    // 10 to 12, and the popover its gap between rows. The bar of the disk is as wide as its panel gives it; tests of
    // its drawing read that width. The slot at the right of a row and the line under its name are for a later version.
    case radiusPopover = "radius.popover"
    case panelPaddingMost = "panel.padding.1"
    case panelGapPopover = "panel.gap.popover"
    case diskBarWidthOnPanel = "disk.bar.width.onPanel"
    case rowReservedControlWidth = "row.reservedControl.0"
    case rowReservedControlHeight = "row.reservedControl.1"
    case rowReservedLine = "row.reservedLine"

    public var points: Double {
        switch self {
        case .rowHeight: 28
        case .rowHeightChart: 32
        case .sidebarWidth: 156
        case .sidebarItem: 28
        case .headerHeight: 48
        case .contentPaddingSide: 20
        case .contentPaddingBottom: 14
        case .popoverWidth: 320
        case .popoverPadding: 8
        case .popoverLine: 38
        case .popoverRow: 36
        case .popoverRowLoad: 44
        case .popoverRowGap: 4
        case .windowDefaultWidth: 760
        case .windowDefaultHeight: 520
        case .windowMinimumWidth: 680
        case .windowMinimumHeight: 440
        case .settingsWidth: 420
        case .radiusItem: 7
        case .radiusControl: 6
        case .radiusPanel: 10
        case .radiusPopover: 14
        case .panelPaddingLeast: 10
        case .panelPaddingMost: 12
        case .panelGapPopover: 4
        case .panelGapHealth: 6
        case .healthColumnFirst: 76
        case .healthColumnLast: 196
        case .healthColumnGap: 12
        case .diskBarWidthOnPanel: 538
        case .focusRingWidth: 2
        case .focusRingOffset: 2
        case .rowReservedControlWidth: 116
        case .rowReservedControlHeight: 20
        case .rowReservedLine: 16
        }
    }
}
