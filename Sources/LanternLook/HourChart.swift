import LanternKit
import SwiftUI

/// The load of the last hour, at the right of its row in the popover. What VoiceOver says of it is said by the row.
struct HourChart: View {
    let bars: LoadBars

    var body: some View {
        let parts = HourChartDrawing.parts(of: bars)
        ZStack {
            ForEach(parts.indices, id: \.self) { place in
                PartShape(part: parts[place].part).fill(Color(parts[place].colour))
            }
        }
        .frame(width: HourChartDrawing.width, height: HourChartDrawing.height)
        // The disc of now ends at the edge of the chart, as in the frames.
        .clipped()
    }
}
