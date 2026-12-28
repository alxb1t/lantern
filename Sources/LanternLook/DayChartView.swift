import LanternKit
import SwiftUI

/// The chart of the last 24 hours, as wide as it is given room. VoiceOver reads it as one sentence, and the number of
/// each peak.
struct DayChartView: View {
    let chart: DayChart

    var body: some View {
        GeometryReader { space in
            let drawing = DayChartDrawing(chart, width: space.size.width)
            ZStack(alignment: .topLeading) {
                drawn(drawing)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(chart.sentence)
                ForEach(drawing.peaks.indices, id: \.self) { place in
                    let peak = drawing.peaks[place]
                    Text(peak.words)
                        .font(.token(.caption))
                        .fontWeight(.semibold)
                        .foregroundStyle(Color(ColourToken.stateWatch))
                        .fixedSize()
                        .frame(width: peak.box.width, height: peak.box.height)
                        .position(x: peak.box.midX, y: peak.box.midY)
                        .accessibilityLabel("Peak, load \(peak.words)")
                }
            }
        }
        .frame(height: DayChartDrawing.height)
    }

    /// The bars, the lines, the words and, on the first day, the note with the small drawing.
    private func drawn(_ drawing: DayChartDrawing) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(drawing.parts.indices, id: \.self) { place in
                PartShape(part: drawing.parts[place].part)
                    .fill(Color(drawing.parts[place].colour))
            }
            ForEach(drawing.words.indices, id: \.self) { place in
                let words = drawing.words[place]
                text(
                    words.text, .axis, words.isNow ? .textPrimary : .textSecondary,
                    words.isNow ? .semibold : .regular, in: words.box, words.side)
            }
            if let note = drawing.note {
                text(note, .row, .textSecondary, .regular, in: DayChartDrawing.noteBox, .leading)
            }
            if let place = drawing.lantern {
                ZStack(alignment: .topLeading) {
                    ForEach(LanternDrawing.parts.indices, id: \.self) { number in
                        PartShape(part: LanternDrawing.parts[number])
                            .fill(Color(ColourToken.drawingLine))
                    }
                }
                .frame(width: LanternDrawing.size.width, height: LanternDrawing.size.height)
                .offset(x: place.x, y: place.y)
            }
        }
    }

    private func text(
        _ words: String, _ type: TypeToken, _ colour: ColourToken, _ weight: Font.Weight,
        in box: CGRect, _ side: DayChartDrawing.Side
    ) -> some View {
        let alignment: Alignment =
            switch side {
            case .leading: .leading
            case .centre: .center
            case .trailing: .trailing
            }
        return Text(words)
            .font(.token(type))
            .fontWeight(weight)
            .foregroundStyle(Color(colour))
            .fixedSize()
            .frame(width: box.width, height: box.height, alignment: alignment)
            .position(x: box.midX, y: box.midY)
    }
}
