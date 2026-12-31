import SwiftUI

/// A row of a list as it is drawn, in any of its states. The columns are the caller's: the one that takes the room
/// that the others leave says so with `frame(maxWidth: .infinity, alignment: .leading)`. At the right the row keeps
/// the slot of the design free, for what can be pressed.
public struct ListRow<Columns: View, Controls: View>: View {
    private let isSelected: Bool
    private let isHovered: Bool
    private let isPressed: Bool
    private let isFocused: Bool
    private let hasChart: Bool
    private let keepsControls: Bool
    private let line: String?
    private let isFlush: Bool
    private let columns: Columns
    private let controls: Controls

    /// It is selected when it is chosen or opened, and focused when the keyboard is at it. `line` stands under the
    /// name; no row of this version has one. A flush row has no slot and no padding at its sides: nothing in it can be
    /// pressed, and it has no controls.
    public init(
        isSelected: Bool = false, isHovered: Bool = false, isPressed: Bool = false,
        isFocused: Bool = false, hasChart: Bool = false, keepsControls: Bool = false,
        line: String? = nil, isFlush: Bool = false, @ViewBuilder columns: () -> Columns,
        @ViewBuilder controls: () -> Controls
    ) {
        self.isFlush = isFlush
        self.isSelected = isSelected
        self.isHovered = isHovered
        self.isPressed = isPressed
        self.isFocused = isFocused
        self.hasChart = hasChart
        self.keepsControls = keepsControls
        self.line = line
        self.columns = columns()
        self.controls = controls()
    }

    public var body: some View {
        RowFace(
            isSelected: isSelected, isHovered: isHovered, isPressed: isPressed,
            isFocused: isFocused, hasChart: hasChart, line: line, isFlush: isFlush
        ) {
            HStack(spacing: 0) { columns }
        }
        .overlay(alignment: .topTrailing) {
            RowSlot(
                isSelected: isSelected, isHovered: isHovered, isPressed: isPressed,
                isFocused: isFocused, hasChart: hasChart, keepsControls: keepsControls,
                controls: controls)
        }
    }
}

extension ListRow where Controls == EmptyView {
    /// A row with nothing to press at its right.
    public init(
        isSelected: Bool = false, isHovered: Bool = false, isPressed: Bool = false,
        isFocused: Bool = false, hasChart: Bool = false, line: String? = nil, isFlush: Bool = false,
        @ViewBuilder columns: () -> Columns
    ) {
        self.init(
            isSelected: isSelected, isHovered: isHovered, isPressed: isPressed,
            isFocused: isFocused, hasChart: hasChart, line: line, isFlush: isFlush,
            columns: columns,
            controls: { EmptyView() })
    }
}

/// A row that can be pressed. The keyboard is that of its list, which says where it is. A flush one has no slot: its
/// words stand at the edges of the list, and its ground reaches a little further out, so that they do not touch the
/// edge of a fill.
public struct ListRowButton<Columns: View, Controls: View>: View {
    private let isSelected: Bool
    private let isFocused: Bool
    private let hasChart: Bool
    private let keepsControls: Bool
    private let line: String?
    private let isFlush: Bool
    private let height: Double?
    private let press: () -> Void
    private let columns: Columns
    private let controls: Controls
    @State private var isHovered = false
    @Environment(\.roomAtRight) private var room

    public init(
        isSelected: Bool = false, isFocused: Bool = false, hasChart: Bool = false,
        keepsControls: Bool = false, line: String? = nil, isFlush: Bool = false,
        height: Double? = nil, press: @escaping () -> Void,
        @ViewBuilder columns: () -> Columns, @ViewBuilder controls: () -> Controls
    ) {
        self.isFlush = isFlush
        self.height = height
        self.isSelected = isSelected
        self.isFocused = isFocused
        self.hasChart = hasChart
        self.keepsControls = keepsControls
        self.line = line
        self.press = press
        self.columns = columns()
        self.controls = controls()
    }

    public var body: some View {
        // Beside a bar that takes room a flush row reaches out less at the right.
        let reachRight = isFlush ? RowLook.reach(in: room) : 0
        Button(action: press) {
            HStack(spacing: 0) { columns }
        }
        .buttonStyle(
            RowStyle(
                isSelected: isSelected, isHovered: isHovered, isFocused: isFocused,
                hasChart: hasChart, line: line, isFlush: isFlush, height: height,
                reachRight: reachRight)
        )
        .focusable(false)
        // They lie over the button and are none of its own, so that each takes its own press.
        .overlay(alignment: .topTrailing) {
            if !isFlush {
                RowSlot(
                    isSelected: isSelected, isHovered: isHovered, isPressed: false,
                    isFocused: isFocused, hasChart: hasChart, keepsControls: keepsControls,
                    controls: controls)
            }
        }
        .onHover { isHovered = $0 }
        .padding(.leading, isFlush ? -RowLook.reach : 0)
        .padding(.trailing, -reachRight)
    }

    private struct RowStyle: ButtonStyle {
        let isSelected: Bool
        let isHovered: Bool
        let isFocused: Bool
        let hasChart: Bool
        let line: String?
        let isFlush: Bool
        let height: Double?
        let reachRight: Double

        func makeBody(configuration: Configuration) -> some View {
            RowFace(
                isSelected: isSelected, isHovered: isHovered, isPressed: configuration.isPressed,
                isFocused: isFocused, hasChart: hasChart, line: line, isFlush: isFlush,
                height: height, reach: isFlush ? RowLook.reach : 0, reachRight: reachRight
            ) {
                configuration.label
            }
        }
    }
}

extension ListRowButton where Controls == EmptyView {
    public init(
        isSelected: Bool = false, isFocused: Bool = false, hasChart: Bool = false,
        line: String? = nil, isFlush: Bool = false, height: Double? = nil,
        press: @escaping () -> Void, @ViewBuilder columns: () -> Columns
    ) {
        self.init(
            isSelected: isSelected, isFocused: isFocused, hasChart: hasChart, line: line,
            isFlush: isFlush, height: height, press: press, columns: columns,
            controls: { EmptyView() })
    }
}

/// The row without what can be pressed at its right: its ground, its columns, the empty slot and the hairline.
private struct RowFace<Content: View>: View {
    let isSelected: Bool
    let isHovered: Bool
    let isPressed: Bool
    let isFocused: Bool
    let hasChart: Bool
    let line: String?
    var isFlush = false
    /// With the hairline, when it is another than that of a row.
    var height: Double?
    /// How far the ground reaches out at the left of the words, and at their right.
    var reach = 0.0
    var reachRight = 0.0
    @ViewBuilder let content: Content
    @Environment(\.isEnabled) var isEnabled

    var body: some View {
        let look = RowLook(
            isSelected: isSelected, isHovered: isHovered, isPressed: isPressed,
            isFocused: isFocused, isEnabled: isEnabled)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                content
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !isFlush {
                    Color.clear
                        .frame(width: RowLook.slot.width, height: RowLook.slot.height)
                        .padding(.leading, Space.five.points)
                }
            }
            // The hairline is the last point of the row.
            .frame(height: (height ?? RowLook.height(hasChart: hasChart)) - 1)
            if let line {
                Text(line)
                    .font(.token(.caption))
                    .foregroundStyle(Color(ColourToken.textSecondary))
                    .frame(height: Dimension.rowReservedLine.points)
                    .padding(.bottom, RowLook.belowLine)
            }
        }
        .font(.token(.row))
        .foregroundStyle(Color(look.text))
        .lineLimit(1)
        .padding(.leading, isFlush ? reach : Space.three.points)
        .padding(.trailing, isFlush ? reachRight : Space.three.points)
        .padding(.bottom, 1)
        .background {
            if let fill = look.fill { Color(fill) }
        }
        .overlay(alignment: .bottom) {
            Color(ColourToken.lineHair).frame(height: 1)
                .padding(.leading, reach)
                .padding(.trailing, reachRight)
        }
        // Inside the edge of the row.
        .overlay {
            if isFocused {
                RoundedRectangle(cornerRadius: Dimension.radiusControl.points, style: .circular)
                    .strokeBorder(
                        Color(ColourToken.accent), lineWidth: Dimension.focusRingWidth.points)
            }
        }
        .contentShape(Rectangle())
    }
}

/// What can be pressed in the slot, when it is there.
private struct RowSlot<Controls: View>: View {
    let isSelected: Bool
    let isHovered: Bool
    let isPressed: Bool
    let isFocused: Bool
    let hasChart: Bool
    let keepsControls: Bool
    let controls: Controls
    @Environment(\.isEnabled) var isEnabled

    var body: some View {
        let look = RowLook(
            isSelected: isSelected, isHovered: isHovered, isPressed: isPressed,
            isFocused: isFocused, isEnabled: isEnabled, keepsControls: keepsControls)
        HStack(spacing: Space.one.points) {
            if look.showsControls { controls }
        }
        // As high as the slot is.
        .controlSize(.small)
        .environment(\.isInPointedRow, isHovered || isPressed)
        // A button with many words is not cut off: it reaches out of the slot to the left, over the empty column.
        .fixedSize(horizontal: true, vertical: false)
        .frame(width: RowLook.slot.width, height: RowLook.slot.height, alignment: .trailing)
        // In the middle of the first line of the row.
        .frame(height: RowLook.height(hasChart: hasChart) - 1)
        .padding(.trailing, Space.three.points)
    }
}

extension View {
    /// Makes this the headers over the columns of a list: small soft words over a hairline, said as one.
    func columnHeader() -> some View {
        font(.token(.caption))
            .fontWeight(.medium)
            .foregroundStyle(Color(ColourToken.textSecondary))
            .lineLimit(1)
            // The hairline is the last point of the header.
            .frame(height: 26)
            .padding(.bottom, 1)
            .overlay(alignment: .bottom) {
                Color(ColourToken.lineHair).frame(height: 1)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
    }
}
