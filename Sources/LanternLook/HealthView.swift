import LanternKit
import SwiftUI

/// The Health view, under the header: five values, each on its own panel with its name and state, its value and a line
/// of plain words, and its trend. `docs/design/SPEC.md`, section 5.4.
///
/// The view is one stop of the keyboard, for it is higher than the smallest window: there Up, Down, Page Up and Page
/// Down scroll it.
struct HealthView: View {
    let content: HealthContent
    /// The room that a scroll bar of this Mac takes when it shows.
    let barRoom: Double
    @FocusState private var focus: Part?
    /// The ring shows where the keyboard is, once it is used.
    @State private var isKeyboardUsed = false
    /// Where the view is scrolled to, and what of it is seen.
    @State private var scroll = ScrollPosition(idType: String.self)
    @State private var place = ScrollPlace()

    private enum Part: Hashable { case rows }

    var body: some View {
        GeometryReader { outside in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if let words = content.firstDays {
                        Text(words)
                            .font(.token(.row))
                            .foregroundStyle(Color(ColourToken.textSecondary))
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(minHeight: TypeToken.row.line)
                            .padding(.bottom, Space.four.points)
                    }
                    VStack(spacing: Dimension.panelGapHealth.points) {
                        ForEach(content.rows, id: \.value) { HealthPanel(row: $0) }
                    }
                }
                .viewPadding()
                .asWide(as: outside.size.width)
            }
            .keyScrolled($scroll, $place)
            // Inside the edges at the sides and at the foot. At the head it reaches up a little, so that it does not run
            // across the first panel.
            .overlay {
                if isKeyboardUsed, focus == .rows {
                    RoundedRectangle(cornerRadius: Dimension.radiusControl.points, style: .circular)
                        .strokeBorder(
                            Color(ColourToken.accent), lineWidth: Dimension.focusRingWidth.points
                        )
                        .padding(.horizontal, Space.three.points)
                        // Left of a bar that takes room (plan 10, D17).
                        .padding(.trailing, place.room(ofBar: barRoom))
                        .padding(.bottom, Space.three.points)
                        .padding(.top, -Space.two.points)
                        .allowsHitTesting(false)
                }
            }
            .part(.rows, $focus) { key in
                guard scroll.used(key, at: place) else { return false }
                isKeyboardUsed = true
                return true
            }
        }
        .noteKeyboard(focus, in: $isKeyboardUsed)
    }
}

/// One value on its panel, which shows the state at its edge. The panel is as high as what is on it.
private struct HealthPanel: View {
    let row: HealthRow

    /// The line of a large figure beside its unit.
    private static let figureLine = 21.0

    var body: some View {
        HStack(alignment: .top, spacing: Dimension.healthColumnGap.points) {
            HStack(alignment: .top, spacing: Dimension.healthColumnGap.points) {
                nameAndState
                    .frame(width: Dimension.healthColumnFirst.points, alignment: .leading)
                valueAndLine
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(row.spoken)
            trend
        }
        // The edge of the panel is its first point.
        .padding(EdgeInsets(top: 11, leading: 13, bottom: 10, trailing: 13))
        .panel(.inWindow, status: row.status)
        .accessibilityElement(children: .contain)
    }

    private var nameAndState: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(row.name)
                .font(.token(.body))
                .fontWeight(.semibold)
                .lineLimit(1)
                .frame(height: TypeToken.value.line)
            if let status = row.status {
                HStack(spacing: Space.two.points) {
                    StateMark(status: status)
                    Text(String(describing: status))
                        .font(.token(.row))
                        .fontWeight(status == .ok ? .regular : .semibold)
                        .foregroundStyle(Color(status.colour))
                }
                .lineLimit(1)
                .frame(height: TypeToken.row.line)
            }
        }
    }

    /// Where the unit does not fit beside the figure, as in the smallest window, it goes under it.
    private var valueAndLine: some View {
        VStack(alignment: .leading, spacing: 3) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: Space.four.points) {
                    figure
                    unit
                }
                .frame(height: Self.figureLine)
                VStack(alignment: .leading, spacing: 0) {
                    figure.frame(height: Self.figureLine)
                    unit.frame(height: TypeToken.body.line)
                }
            }
            .lineLimit(1)
            if let line = row.line {
                Text(line)
                    .font(.token(.row))
                    .foregroundStyle(Color(ColourToken.textSecondary))
                    .lineLimit(3)
                    .truncationMode(.middle)
                    .fixedSize(horizontal: false, vertical: true)
                    // The lines of SF Pro are a point lower than those of the frames.
                    .lineSpacing(1)
                    .padding(.vertical, 0.5)
            } else {
                // The frames keep its gap.
                Color.clear.frame(height: 0)
            }
        }
        // In the frames the column is half a point higher than its lines here. It shows where the trend is not higher:
        // beside a line of two, and without a trend.
        .padding(.bottom, 0.5)
    }

    @ViewBuilder private var figure: some View {
        switch row.figure {
        case .value(let text):
            Text(text).font(.token(.value))
        case .missing(let text):
            Text(text)
                .font(.token(.value))
                .fontWeight(.regular)
                .foregroundStyle(Color(ColourToken.textSecondary))
        }
    }

    @ViewBuilder private var unit: some View {
        if let unit = row.unit {
            Text(unit)
                .font(.token(.body))
                .foregroundStyle(Color(ColourToken.textSecondary))
        }
    }

    /// The column of the trend stays as wide without one.
    @ViewBuilder private var trend: some View {
        if let trend = row.trend {
            Trend(trend: trend)
        } else {
            Color.clear.frame(width: Dimension.healthColumnLast.points, height: 0)
        }
    }
}
