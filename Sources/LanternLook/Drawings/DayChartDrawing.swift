import Foundation
import LanternKit

/// The chart of the last 24 hours, in points from its top left, at any width: `docs/design/SPEC.md`, sections 5.1 and 10.
/// 144 bars of ten minutes, whatever the width: the bars grow with it.
struct DayChartDrawing {
    static let height = 146.0
    /// Right of the plot, where the line of the limit has its name.
    static let roomAtRight = 45.6
    /// From the baseline to the highest load of the scale.
    static let plotHeight = 108.0
    /// Where the bars stand.
    static let base = 126.0
    static let nowDiscRadius = 7.0
    /// The number over a peak.
    static let peakSize = CGSize(width: 36, height: 16)
    /// The note of the first day. Its lantern is in `LanternDrawing`.
    static let noteBox = CGRect(x: 0, y: 88, width: 200, height: 18)

    /// The top of the band of a choice and of the rule of the pointer.
    private static let plotTop = base - plotHeight - 2
    /// Half the width of a label of the axis, about.
    private static let halfLabel = 14.0
    /// So near to `now` a label would lie on it.
    private static let roomForNow = 28.0

    /// The bars and lines, the lowest first.
    private(set) var parts: [ColouredPart] = []
    /// The same, as they are filled: few fills in place of a view for each bar and line.
    private(set) var fills: [Fill] = []
    /// The words of the axis and of the line of the limit.
    private(set) var words: [Words] = []
    /// The numbers over the peaks, the oldest first.
    private(set) var peaks: [PeakNumber] = []
    /// That of the first day, and where its lantern stands.
    private(set) var note: String?
    private(set) var lantern: CGPoint?

    /// How a text stands in its box.
    enum Side { case leading, centre, trailing }

    struct Words: Equatable {
        let text: String
        let box: CGRect
        let side: Side
        /// The label `now`, which is lit.
        var isNow = false
    }

    struct PeakNumber: Equatable {
        let words: String
        let box: CGRect
        /// When the peak began.
        let began: Date
        /// The number of the chosen peak stands on a pill.
        let isChosen: Bool
    }

    /// The rule that follows the pointer, and what stands beside it.
    struct Pointer: Equatable {
        let rule: ColouredPart
        let words: Words
    }

    /// How far the band of a choice reaches beside its bars.
    private static let beside = 1.8
    /// The room that the words of the pointer take, at the most.
    private static let pointerRoom = 100.0
    private static let pointerGap = 4.0

    private let plot: Double
    /// From the left of one bar to that of the next.
    private var pitch: Double { plot / Double(LoadDay.barCount) }
    private var barWidth: Double { pitch * 2 / 3 }

    init(_ chart: DayChart, width: Double) {
        let plot = max(width - Self.roomAtRight, 0)
        self.plot = plot
        let unit = Self.plotHeight / chart.scale.top
        let line = Self.base - chart.scale.limit * unit

        // Under the bars.
        if let chosen = chart.chosen { addBand(chosen) }
        addBars(chart, unit: unit, line: line)
        if let name = chart.scale.lineWords {
            parts.append(Self.line(from: CGPoint(0, line + 0.5), to: CGPoint(plot, line + 0.5)))
            words.append(
                Words(
                    text: name,
                    box: CGRect(x: width - 60, y: line - 5.5, width: 60, height: 12),
                    side: .trailing))
        }
        parts.append(
            Self.line(from: CGPoint(0, Self.base + 0.5), to: CGPoint(plot, Self.base + 0.5)))
        addAxis(chart.ticks)
        addPeaks(chart.peaks, width: width)
        fills = Fill.of(parts)

        // The note and the drawing stand in the empty part, before the history, when it has room for both.
        if let text = chart.historyNote, let bar = chart.historyBar,
            Double(bar) * pitch >= LanternDrawing.inChart.x + LanternDrawing.size.width
        {
            note = text
            lantern = LanternDrawing.inChart
        }
    }

    /// The band over the height of the plot, and its two rules, which run below the baseline.
    private mutating func addBand(_ bars: ClosedRange<Int>) {
        let left = Double(bars.lowerBound) * pitch - Self.beside
        let right = Double(bars.upperBound) * pitch + barWidth + Self.beside
        let top = Self.plotTop
        parts.append(
            ColouredPart(
                part: .box(left, top, right - left, Self.base - top), colour: .fillSelected))
        let rules = [left - 0.5, right + 0.5].flatMap { x -> [DrawnPart.Step] in
            [.move(CGPoint(x, top)), .line(CGPoint(x, Self.base + 4))]
        }
        parts.append(
            ColouredPart(
                part: DrawnPart(.outline(rules), .line(width: 1, hasRoundEnds: false)),
                colour: .accent))
    }

    private mutating func addBars(_ chart: DayChart, unit: Double, line: Double) {
        for (place, load) in chart.loads.enumerated() {
            guard let load else { continue }
            let isNow = chart.isLit && place == chart.loads.count - 1
            // Beside a choice all other bars step back, but for that of now.
            let isAside = chart.chosen.map { !$0.contains(place) } ?? false
            let x = Double(place) * pitch
            let bar = load * unit
            let below = min(bar, Self.base - line)
            if isNow {
                let top = CGPoint(x + barWidth / 2, Self.base - below)
                parts.insert(
                    ColouredPart(
                        part: DrawnPart(.disc(top, radius: Self.nowDiscRadius)), colour: .chartNow),
                    at: 0)
            }
            parts.append(
                ColouredPart(
                    part: .box(x, Self.base - below, barWidth, below),
                    colour: isNow ? .textPrimary : isAside ? .chartSoft : .chartInk))
            if bar > below {
                // Overloaded.
                parts.append(
                    ColouredPart(
                        part: .box(x, Self.base - bar, barWidth, bar - below),
                        colour: isAside ? .chartSoft : .stateWatch))
            }
        }
    }

    private mutating func addAxis(_ ticks: [DayChart.Tick]) {
        for tick in ticks {
            let x = tick.place * plot
            parts.append(Self.line(from: CGPoint(x, Self.base), to: CGPoint(x, Self.base + 4)))
            guard plot - x >= Self.roomForNow else { continue }
            let isAtStart = x < Self.halfLabel
            words.append(
                Words(
                    text: tick.words,
                    box: CGRect(
                        x: isAtStart ? 0 : x - 20, y: 132.5, width: 40, height: 12),
                    side: isAtStart ? .leading : .centre))
        }
        parts.append(Self.line(from: CGPoint(plot, Self.base), to: CGPoint(plot, Self.base + 4)))
        words.append(
            Words(
                text: "now", box: CGRect(x: plot - 20, y: 132.5, width: 40, height: 12),
                side: .centre, isNow: true))
    }

    /// Where two numbers would lie on each other, the higher one is drawn, but that of a chosen peak always.
    private mutating func addPeaks(_ marks: [DayChart.PeakMark], width: Double) {
        var kept: [(mark: DayChart.PeakMark, box: CGRect)] = []
        for mark in marks.sorted(by: {
            ($0.isChosen ? 1 : 0, $0.load) > ($1.isChosen ? 1 : 0, $1.load)
        }) {
            let centre = Double(mark.bar) * pitch + barWidth / 2
            let x = min(max(centre - Self.peakSize.width / 2, 0), width - Self.peakSize.width)
            let box = CGRect(origin: CGPoint(x, 0), size: Self.peakSize)
            if !kept.contains(where: { $0.box.intersects(box) }) { kept.append((mark, box)) }
        }
        peaks = kept.sorted { $0.box.minX < $1.box.minX }.map {
            PeakNumber(
                words: $0.mark.words, box: $0.box, began: $0.mark.stretch.start,
                isChosen: $0.mark.isChosen)
        }
    }

    // MARK: The pointer

    /// What a click at this place does: on a number its peak is meant, and elsewhere in the plot the bar. Right of the
    /// plot and outside the chart it does nothing.
    func step(at point: CGPoint) -> LoadStep? {
        if let peak = peaks.first(where: { $0.box.contains(point) }) { return .peak(peak.began) }
        return bar(at: point).map(LoadStep.bar)
    }

    /// The rule at the middle of the bar under the pointer. Its words stand at its right, and at its left where the
    /// room ends.
    func pointer(at point: CGPoint, chart: DayChart) -> Pointer? {
        guard let place = bar(at: point) else { return nil }
        let x = Double(place) * pitch + barWidth / 2
        let top = Self.plotTop
        let isLeft = x + Self.pointerGap + Self.pointerRoom > plot
        let box = CGRect(
            x: isLeft ? x - Self.pointerGap - Self.pointerRoom : x + Self.pointerGap,
            y: top + 4, width: Self.pointerRoom, height: 12)
        return Pointer(
            rule: ColouredPart(
                part: DrawnPart(
                    .outline([.move(CGPoint(x, top)), .line(CGPoint(x, Self.base + 4))]),
                    .line(width: 1, dash: [2, 2], hasRoundEnds: false)),
                colour: .accent),
            words: Words(
                text: chart.pointerWords(ofBar: place), box: box,
                side: isLeft ? .trailing : .leading))
    }

    private func bar(at point: CGPoint) -> Int? {
        guard point.x >= 0, point.x < plot, point.y >= 0, point.y <= Self.height else { return nil }
        return min(Int(point.x * Double(LoadDay.barCount) / plot), LoadDay.barCount - 1)
    }

    private static func line(from start: CGPoint, to end: CGPoint) -> ColouredPart {
        ColouredPart(
            part: DrawnPart(
                .outline([.move(start), .line(end)]), .line(width: 1, hasRoundEnds: false)),
            colour: .lineScale)
    }
}

/// Keeps the drawing of the day's chart that was made last: it is made anew only when the chart or the width is another,
/// not at each pass of the view (plan 12, row 22).
final class KeptDayChart {
    private var last: (chart: DayChart, width: Double, drawing: DayChartDrawing)?
    private(set) var makings = 0

    func drawing(of chart: DayChart, width: Double) -> DayChartDrawing {
        if let last, last.width == width, last.chart == chart { return last.drawing }
        let drawing = DayChartDrawing(chart, width: width)
        makings += 1
        last = (chart, width, drawing)
        return drawing
    }
}
