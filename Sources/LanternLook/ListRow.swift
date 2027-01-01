import SwiftUI

/// A row of a list as it is drawn, with the pointer or the keyboard at it or not. The columns are the caller's: the one
/// that takes the room that the others leave says so with `frame(maxWidth: .infinity, alignment: .leading)`. The row
/// keeps no room beside them: what can be pressed in a row stands in one of its columns.
public struct ListRow<Columns: View>: View {
    private let isHovered: Bool
    private let isFocused: Bool
    private let hasChart: Bool
    private let columns: Columns

    /// It is focused when the keyboard is at it. With a chart in a column it is higher.
    public init(
        isHovered: Bool = false, isFocused: Bool = false, hasChart: Bool = false,
        @ViewBuilder columns: () -> Columns
    ) {
        self.isHovered = isHovered
        self.isFocused = isFocused
        self.hasChart = hasChart
        self.columns = columns()
    }

    public var body: some View {
        RowFace(isHovered: isHovered, isFocused: isFocused, hasChart: hasChart) {
            HStack(spacing: 0) { columns }
        }
    }
}

/// A row that can be pressed. The keyboard is that of its list, which says where it is. It is selected when it is
/// opened. Its words stand at the edges of the list, and its ground reaches a little further out, so that they do not
/// touch the edge of a fill.
public struct ListRowButton<Columns: View>: View {
    private let isSelected: Bool
    private let isFocused: Bool
    private let height: Double?
    private let press: () -> Void
    private let columns: Columns
    @State private var isHovered = false
    @Environment(\.roomAtRight) private var room

    public init(
        isSelected: Bool = false, isFocused: Bool = false, height: Double? = nil,
        press: @escaping () -> Void, @ViewBuilder columns: () -> Columns
    ) {
        self.isSelected = isSelected
        self.isFocused = isFocused
        self.height = height
        self.press = press
        self.columns = columns()
    }

    public var body: some View {
        // Beside a bar that takes room a row reaches out less at the right.
        let reachRight = RowLook.reach(in: room)
        Button(action: press) {
            HStack(spacing: 0) { columns }
        }
        .buttonStyle(
            RowStyle(
                isSelected: isSelected, isHovered: isHovered, isFocused: isFocused, height: height,
                reachRight: reachRight)
        )
        .focusable(false)
        .onHover { isHovered = $0 }
        .padding(.leading, -RowLook.reach)
        .padding(.trailing, -reachRight)
    }

    private struct RowStyle: ButtonStyle {
        let isSelected: Bool
        let isHovered: Bool
        let isFocused: Bool
        let height: Double?
        let reachRight: Double

        func makeBody(configuration: Configuration) -> some View {
            RowFace(
                isSelected: isSelected, isHovered: isHovered, isPressed: configuration.isPressed,
                isFocused: isFocused, height: height, reach: RowLook.reach, reachRight: reachRight
            ) {
                configuration.label
            }
        }
    }
}

/// What both rows draw: the ground, the columns and the hairline.
private struct RowFace<Content: View>: View {
    var isSelected = false
    let isHovered: Bool
    var isPressed = false
    let isFocused: Bool
    var hasChart = false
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
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            // The hairline is the last point of the row.
            .frame(height: (height ?? RowLook.height(hasChart: hasChart)) - 1)
            .font(.token(.row))
            .foregroundStyle(Color(look.text))
            .lineLimit(1)
            .padding(.leading, reach)
            .padding(.trailing, reachRight)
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
                    RoundedRectangle(
                        cornerRadius: Dimension.radiusControl.points, style: .circular
                    )
                    .strokeBorder(
                        Color(ColourToken.accent), lineWidth: Dimension.focusRingWidth.points)
                }
            }
            .contentShape(Rectangle())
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
