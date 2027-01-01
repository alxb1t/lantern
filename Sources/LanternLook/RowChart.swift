import LanternKit
import SwiftUI

/// The chart of a row of Hogs, by hour or by eight hours.
struct RowChart: View {
    let bars: [Double?]
    let isLit: Bool
    /// What VoiceOver says of it.
    let label: String

    var body: some View {
        let fills = Fill.of(RowChartDrawing.parts(of: bars, isLit: isLit))
        ZStack {
            ForEach(fills.indices, id: \.self) { place in
                FillShape(parts: fills[place].parts).fill(Color(fills[place].colour))
            }
        }
        .frame(width: RowChartDrawing.width, height: RowChartDrawing.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isImage)
    }
}
