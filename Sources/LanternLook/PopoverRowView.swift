import LanternKit
import SwiftUI

/// One row of the popover: a button on a panel.
struct PopoverRowView: View {
    private let row: PopoverRow
    private let isFocused: Bool
    private let press: () -> Void
    @State private var isHovered = false

    /// It is focused when the keyboard is at it.
    init(row: PopoverRow, isFocused: Bool, press: @escaping () -> Void) {
        self.row = row
        self.isFocused = isFocused
        self.press = press
    }

    var body: some View {
        Button(action: press) {
            HStack(spacing: Space.five.points) {
                Text(row.name)
                    .foregroundStyle(Color(ColourToken.textSecondary))
                    .frame(width: 46, alignment: .leading)
                HStack(spacing: Space.three.points) {
                    ForEach(row.value.indices, id: \.self) { WordsView(words: row.value[$0]) }
                }
                // The longest, `memory pressure warning`, is a little wider than its room: it is drawn a little closer,
                // and smaller, before it is cut.
                .allowsTightening(true)
                .minimumScaleFactor(0.9)
                .frame(maxWidth: .infinity, alignment: .leading)
                side
            }
            .font(.token(.body))
            .lineLimit(1)
            // The edge is a part of the row, as it is in the frames.
            .padding(.horizontal, Dimension.panelPaddingLeast.points + 1)
            .frame(height: height)
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle(status: row.status, isHovered: isHovered))
        .focusable(false)
        .focusRing(isFocused, radius: .radiusPanel)
        // The ring lies over the rows beside it.
        .zIndex(isFocused ? 1 : 0)
        .onHover { isHovered = $0 }
        .accessibilityLabel(row.label)
    }

    private var height: Double {
        (row.view == .load ? Dimension.popoverRowLoad : .popoverRow).points
    }

    @ViewBuilder private var side: some View {
        switch row.side {
        case .nothing: EmptyView()
        case .state(let words): WordsView(words: words)
        case .chart(let bars): HourChart(bars: bars)
        case .noHistory(let text):
            Text(text)
                .font(.token(.caption))
                .foregroundStyle(Color(ColourToken.textSecondary))
        }
    }
}

private struct RowStyle: ButtonStyle {
    let status: Status?
    let isHovered: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .panel(
                .rowOfPopover, status: status, isHovered: isHovered,
                isPressed: configuration.isPressed)
    }
}

/// A few words of a row, by how much they weigh.
private struct WordsView: View {
    let words: PopoverRow.Words

    var body: some View {
        switch words {
        case .strong(let text):
            Text(text).fontWeight(.medium).foregroundStyle(Color(ColourToken.textPrimary))
        case .soft(let text):
            Text(text).foregroundStyle(Color(ColourToken.textSecondary))
        case .marked(let status, let text):
            HStack(spacing: Space.two.points) {
                StateMark(status: status)
                Text(text).fontWeight(.semibold).foregroundStyle(Color(status.colour))
            }
        }
    }
}
