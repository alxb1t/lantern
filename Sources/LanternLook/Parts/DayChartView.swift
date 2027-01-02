import LanternKit
import Observation
import SwiftUI

/// The chart of the last 24 hours, as wide as it is given room. A click chooses a peak or a bar, and a dashed rule
/// follows the pointer. VoiceOver reads it as one sentence with what is chosen as its value, a step reads each bar, and
/// the number of each peak is a button.
struct DayChartView: View {
    let chart: DayChart
    var selection: LoadContent.Selection?
    var isFocused = false
    var take: (LoadStep) -> Void = { _ in }
    /// A click gives the chart the keyboard, wherever in it.
    var clicked: () -> Void = {}
    /// Where the pointer is. Only the view of the rule reads it, so a move of the pointer does not draw the bars anew.
    @State private var pointer = ChartPointer()
    @State private var kept = KeptDayChart()

    var body: some View {
        GeometryReader { space in
            let drawing = kept.drawing(of: chart, width: space.size.width)
            ZStack(alignment: .topLeading) {
                drawn(drawing)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(chart.sentence)
                    .accessibilityValue(selection?.words ?? "")
                    .accessibilityAdjustableAction { direction in
                        switch direction {
                        case .increment: take(.laterBar)
                        case .decrement: take(.earlierBar)
                        @unknown default: break
                        }
                    }
                ForEach(drawing.peaks.indices, id: \.self) { place in
                    number(drawing.peaks[place])
                }
                PointerRule(pointer: pointer, drawing: drawing, chart: chart)
            }
            .frame(width: space.size.width, height: DayChartDrawing.height, alignment: .topLeading)
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: LocalCoordinateSpace()) { place in
                clicked()
                if let step = drawing.step(at: place) { take(step) }
            }
            .onContinuousHover(coordinateSpace: LocalCoordinateSpace()) { phase in
                switch phase {
                case .active(let place): pointer.place = place
                case .ended: pointer.place = nil
                }
            }
            // As a button of the system does, it takes also the click that brings the window to the front.
            .allowsWindowActivationEvents(true)
        }
        .frame(height: DayChartDrawing.height)
        .focusRingAtEdge(isFocused, radius: .radiusControl)
    }

    /// The number over a peak, on its pill when that peak is chosen.
    private func number(_ peak: DayChartDrawing.PeakNumber) -> some View {
        Text(peak.words)
            .font(.token(.caption))
            .fontWeight(.semibold)
            .foregroundStyle(Color(peak.isChosen ? ColourToken.accent : .stateWatch))
            .fixedSize()
            .frame(width: peak.box.width, height: peak.box.height)
            .background {
                if peak.isChosen {
                    RoundedRectangle(cornerRadius: 4, style: .circular)
                        .fill(Color(ColourToken.fillSelected))
                }
            }
            .position(x: peak.box.midX, y: peak.box.midY)
            .accessibilityLabel("Peak, load \(peak.words)")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { take(.peak(peak.began)) }
    }

    /// The bars, the lines, the words and, on the first day, the note with the small drawing.
    private func drawn(_ drawing: DayChartDrawing) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(drawing.fills.indices, id: \.self) { place in
                FillShape(parts: drawing.fills[place].parts)
                    .fill(Color(drawing.fills[place].colour))
            }
            ForEach(drawing.words.indices, id: \.self) { place in
                let words = drawing.words[place]
                chartText(
                    words.text, .axis, words.isNow ? .textPrimary : .textSecondary,
                    words.isNow ? .semibold : .regular, in: words.box, words.side)
            }
            if let note = drawing.note {
                chartText(
                    note, .row, .textSecondary, .regular, in: DayChartDrawing.noteBox, .leading)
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
}

/// Where the pointer is, while it is over the chart.
@Observable
final class ChartPointer {
    var place: CGPoint?
}

/// The dashed rule that follows the pointer, and what stands beside it.
private struct PointerRule: View {
    let pointer: ChartPointer
    let drawing: DayChartDrawing
    let chart: DayChart

    var body: some View {
        if let place = pointer.place, let shown = drawing.pointer(at: place, chart: chart) {
            PartShape(part: shown.rule.part)
                .fill(Color(shown.rule.colour))
                .accessibilityHidden(true)
            chartText(
                shown.words.text, .axis, .textPrimary, .regular, in: shown.words.box,
                shown.words.side
            )
            .accessibilityHidden(true)
        }
    }
}

/// Words of the chart, in their box.
@MainActor
private func chartText(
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
