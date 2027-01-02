import LanternKit
import SwiftUI

/// The trend of a value of the health, with its three words under it. VoiceOver reads it as one sentence.
struct Trend: View {
    let trend: HealthTrend

    var body: some View {
        let drawing = TrendDrawing(trend)
        ZStack(alignment: .topLeading) {
            ForEach(drawing.parts.indices, id: \.self) { place in
                PartShape(part: drawing.parts[place].part, lineJoin: .round)
                    .fill(Color(drawing.parts[place].colour))
            }
            ForEach(drawing.words.indices, id: \.self) { place in
                text(drawing.words[place])
            }
        }
        .frame(width: TrendDrawing.width, height: TrendDrawing.height, alignment: .topLeading)
        // As the frames cut it: the disc of now reaches past the right edge.
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(trend.label)
        .accessibilityAddTraits(.isImage)
    }

    /// The words stand with their baseline on one line, and by their width where the drawing says.
    private func text(_ words: TrendDrawing.Words) -> some View {
        let baseline = TrendDrawing.labelBaseline
        return Text(words.text)
            .font(.token(.axis))
            .fontWeight(words.isNow ? .semibold : .regular)
            .foregroundStyle(Color(words.colour))
            .fixedSize()
            .alignmentGuide(.leading) { size in -words.left(width: size.width) }
            .alignmentGuide(.top) { size in size[.firstTextBaseline] - baseline }
    }
}
