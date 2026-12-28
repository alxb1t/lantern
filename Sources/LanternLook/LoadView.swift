import LanternKit
import SwiftUI

/// The Load view, under the header: the load now, the last 24 hours, and what uses the CPU now. It scrolls under the
/// header. `docs/design/SPEC.md`, section 5.1.
struct LoadView: View {
    let content: LoadContent

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                LoadFigure(figure: content.figure)
                    .padding(.bottom, Space.six.points)
                DayChartView(chart: content.chart)
                ProcessList(
                    title: LoadContent.nowTitle, cpuOfDayTitle: content.cpuOfDayTitle,
                    rows: content.rows
                )
                .padding(.top, Space.five.points)
            }
            .padding(.horizontal, Dimension.contentPaddingSide.points)
            .padding(.bottom, Dimension.contentPaddingBottom.points)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

/// The one large number with its level, or the word that there is no data.
private struct LoadFigure: View {
    let figure: LoadContent.Figure?

    var body: some View {
        Group {
            if let figure {
                HStack(alignment: .firstTextBaseline, spacing: Space.five.points) {
                    Text(figure.number)
                        .font(.token(.figure))
                        .tracking(-0.5)
                    HStack(alignment: .firstTextBaseline, spacing: Space.two.points) {
                        if let mark = figure.mark { StateMark(status: mark) }
                        Text(figure.level)
                            .font(.token(.title))
                            .foregroundStyle(Color(figure.mark?.colour ?? .textPrimary))
                    }
                    Text(figure.words)
                        .font(.token(.body))
                        .foregroundStyle(Color(ColourToken.textSecondary))
                }
                .accessibilityElement(children: .combine)
            } else {
                Text(LoadContent.noData)
                    .font(.token(.title))
                    .foregroundStyle(Color(ColourToken.textSecondary))
            }
        }
        .lineLimit(1)
        .frame(height: TypeToken.figure.line)
    }
}
