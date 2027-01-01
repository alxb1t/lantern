import Foundation
import LanternPretend
import Testing

@testable import LanternKit
@testable import LanternLook

private func page(_ frame: String, isDark: Bool) throws -> String {
    let file = "docs/design/html/\(frame).\(isDark ? "dark" : "light").html"
    return try String(contentsOf: packageFolder.appending(path: file), encoding: .utf8)
}

private func design(_ frame: String, isDark: Bool) throws -> DesignDrawing {
    let page = try page(frame, isDark: isDark)
    let start = try #require(
        page.range(of: "<svg role=\"img\" aria-label=\"Load over the last 24 hours"))
    let end = try #require(page[start.upperBound...].range(of: "</svg>"))
    return try DesignDrawing(svg: String(page[start.lowerBound..<end.lowerBound]))
}

private func inOrder(_ marks: [Mark]) -> [Mark] {
    marks.sorted {
        ($0.colour, $0.places[0], $0.places[1]) < ($1.colour, $1.places[0], $1.places[1])
    }
}

private func isFilled(_ part: DrawnPart) -> Bool { part.ink == .filled }

@Test(arguments: LoadScene.allCases, [true, false])
func theDayChartIsThatOfItsFrame(scene: LoadScene, isDark: Bool) throws {
    let frame = try design(scene.frame, isDark: isDark)
    let drawing = DayChartDrawing(scene.content.chart, width: 564)
    func colour(_ part: ColouredPart) -> String {
        written(isDark ? part.colour.dark : part.colour.light)
    }

    let drawn = drawing.parts.filter { isFilled($0.part) }.compactMap { part -> Mark? in
        switch part.part.shape {
        case .box(let box, _): Mark(colour(part), box)
        case .disc(let centre, let radius):
            Mark(colour(part), box(round: centre, radius))
        case .outline: nil
        }
    }
    var expected = marks(frame)
    // The frames draw the bar of now twice: in ink, and over it lit.
    let lit = written(isDark ? ColourToken.textPrimary.dark : ColourToken.textPrimary.light)
    // With a choice the one under it is soft.
    let under = [ColourToken.chartInk, .chartSoft].map { written(isDark ? $0.dark : $0.light) }
    let litPlaces = expected.filter { $0.colour == lit }.map(\.places)
    expected.removeAll { under.contains($0.colour) && litPlaces.contains($0.places) }
    #expect(drawn.count == expected.count)
    for (one, other) in zip(inOrder(drawn), inOrder(expected)) {
        #expect(one == other, "\(one.colour) \(one.places) for \(other.colour) \(other.places)")
    }

    // The line of the limit, the baseline and the ticks.
    let lines = drawing.parts.filter { !isFilled($0.part) }
    let designLines = zip(frame.colours, frame.parts).filter { !isFilled($0.1) }
    #expect(lines.map { inWords($0.part) } == designLines.map { inWords($0.1) })
    #expect(lines.map(colour) == designLines.map(\.0))
}

/// The words of the axis, of the line of the limit and of the peaks stand where the frame has them.
@Test(arguments: LoadScene.allCases)
func theWordsOfTheChartStandWhereTheFrameHasThem(scene: LoadScene) throws {
    let page = try page(scene.frame, isDark: true)
    let drawing = DayChartDrawing(scene.content.chart, width: 564)

    let written = page.matches(
        of: /<text x="([\d.]+)" y="([\d.]+)" text-anchor="(\w+)"[^>]*>([^<]*)</
    ).map { "\($0.output.4) \($0.output.3) \(Double($0.output.1) ?? 0)" }
    let drawn = drawing.words.map { words in
        let (anchor, x) =
            switch words.side {
            case .leading: ("start", words.box.minX)
            case .centre: ("middle", words.box.midX)
            case .trailing: ("end", words.box.maxX)
            }
        return "\(words.text) \(anchor) \((x * 100).rounded() / 100)"
    }
    #expect(drawn == written)

    let numbers = page.matches(
        of: /aria-label="Peak, load [\d.]+"[^>]*left: ([\d.]+)px; top: 0/
    ).map { Double($0.output.1) ?? 0 }
    #expect(drawing.peaks.map { (Double($0.box.minX) * 10).rounded() / 10 } == numbers)

    let hasLantern = page.contains("left: 204px; top: 93.1px")
    #expect(drawing.lantern == (hasLantern ? CGPoint(x: 204, y: 93.1) : nil))
    #expect((drawing.note != nil) == page.contains("History starts today at 13:44."))
}

private func chart(
    _ rows: [Minute] = [], peaks: [Peak] = [], began: Double? = 1_000_000, cores: Int? = 10,
    later: Double = 0
) -> DayChart {
    let end = Date(timeIntervalSince1970: 1_798_714_800 + later)
    return DayChart(
        LoadDay(
            rows: rows, peaks: peaks, at: end, cores: cores, historyBegan: began.map { end - $0 }),
        clock: PopoverScene.clock)
}

/// A row that ends so many bars before the end of the chart, and is as long as a bar.
private func bar(_ place: Int, _ load: Double) -> Minute {
    let start = Date(timeIntervalSince1970: 1_798_714_800) - Double(144 - place) * 600
    return Minute(start: start, end: start + 600, load: load, cores: 10)
}

private func boxes(_ drawing: DayChartDrawing) -> [CGRect] {
    drawing.parts.compactMap { if case .box(let box, _) = $0.part.shape { box } else { nil } }
}

@Test func aWiderChartHasWiderBars() {
    let drawing = DayChartDrawing(chart([bar(0, 5), bar(143, 5)]), width: 709.2)

    // A plot of 663.6: 144 bars of 4.608, each two thirds of that wide.
    let box = boxes(drawing)
    #expect(box.map(\.minX).map { ($0 * 100).rounded() / 100 } == [0, 658.99])
    #expect(box.allSatisfy { abs($0.width - 3.072) < 0.001 })
    #expect(drawing.words.last?.box.midX == 663.6)
}

/// To a thousandth of a point, as far as two ways of reckoning agree.
private func near<Number: BinaryFloatingPoint>(_ numbers: [Number]) -> [Double] {
    numbers.map { (Double($0) * 1_000).rounded() / 1_000 }
}

/// The colours of the boxes, the oldest bar first: what is below the line, and then what is above it.
private func colours(_ drawing: DayChartDrawing) -> [ColourToken] {
    drawing.parts.compactMap {
        if case .box = $0.part.shape { $0.colour } else { nil }
    }
}

/// The lines, without the ticks of the axis: that of the limit, when there is one, and the baseline.
private func lines(_ drawing: DayChartDrawing) -> [Double] {
    drawing.parts.compactMap { part in
        guard case .outline(let steps) = part.part.shape, case .move(let from) = steps.first,
            case .line(let to) = steps.last, from.y == to.y
        else { return nil }
        return from.y
    }
}

@Test func aDayBelowTheLimitHasAScaleToTwiceTheCoresNoAmberAndNoLine() {
    let drawing = DayChartDrawing(chart([bar(0, 18.9), bar(1, 20)]), width: 564)

    // A load of 20 is at the top of the plot, which is 108 high.
    let low: [Double] = [23.94, 18]
    #expect(near(boxes(drawing).map(\.minY)) == low)
    #expect(colours(drawing) == [.chartInk, .chartInk])
    #expect(lines(drawing) == [126.5])
    #expect(!drawing.words.map(\.text).contains("130"))
}

@Test func aDayWithAnOverloadHasItsLineAtTheLimitAndAmberAboveIt() throws {
    let drawing = DayChartDrawing(chart([bar(0, 189), bar(1, 61)]), width: 564)

    // The scale ends at 189, and the line stands at 130.
    let line: Double = 51.714
    let box = boxes(drawing)
    let ends: [Double] = [126, line, 126]
    let beginnings: [Double] = [line, 18, 91.143]
    #expect(near(box.map(\.maxY)) == ends)
    #expect(near(box.map(\.minY)) == beginnings)
    #expect(colours(drawing) == [.chartInk, .stateWatch, .chartInk])
    let both: [Double] = [52.214, 126.5]
    #expect(near(lines(drawing)) == both)
    let words = try #require(drawing.words.first)
    #expect(words.text == "130")
    #expect(words.side == .trailing)
    #expect(near([words.box.midY]) == [52.214])
}

@Test func aBarAtTheLimitHasTheLineAtTheTopOfThePlotAndNoAmber() {
    let drawing = DayChartDrawing(chart([bar(0, 130)]), width: 564)

    #expect(near(boxes(drawing).map(\.minY)) == [18.0])
    #expect(colours(drawing) == [.chartInk])
    let both: [Double] = [18.5, 126.5]
    #expect(near(lines(drawing)) == both)
    #expect(drawing.words.first?.text == "130")
}

/// With a choice the bars beside it step back, and so does what of them is above the line.
@Test func besideAChoiceTheAmberStepsBackToo() {
    let end = Date(timeIntervalSince1970: 1_798_714_800)
    let day = LoadDay(rows: [bar(10, 189), bar(20, 150)], at: end, cores: 10)
    let chosen = day.choice(after: .bar(20), from: nil)
    let drawing = DayChartDrawing(
        DayChart(day, clock: PopoverScene.clock, choice: chosen), width: 564)

    // The first box is the band of the choice.
    #expect(
        Array(colours(drawing).dropFirst()) == [.chartSoft, .chartSoft, .chartInk, .stateWatch])
}

@Test func onAMacOfFourCoresTheLineStandsAtFiftyTwo() {
    let drawing = DayChartDrawing(chart([bar(0, 104)], cores: 4), width: 564)

    // Half way up to 104.
    let halves: [Double] = [72, 18]
    let both: [Double] = [72.5, 126.5]
    #expect(near(boxes(drawing).map(\.minY)) == halves)
    #expect(near(lines(drawing)) == both)
    // Written as any load: below 100 with a decimal (plan 10, D6).
    #expect(drawing.words.first?.text == "52.0")
}

@Test func withoutCoresThereIsNoLineOfTheLimit() {
    let drawing = DayChartDrawing(chart(cores: nil), width: 564)

    #expect(lines(drawing) == [126.5])
}

@Test func aLabelThatWouldLieOnNowIsLeftOut() {
    // Eleven o'clock: nine was two hours ago, and twelve, at the left, was 23.
    let end = Date(timeIntervalSince1970: 1_798_714_800 - 7_200 + 600)
    let chart = DayChart(LoadDay(at: end), clock: PopoverScene.clock)
    let drawing = DayChartDrawing(chart, width: 564)

    #expect(chart.ticks.last?.words == "09:00")
    #expect(!drawing.words.map(\.text).contains("09:00"))
    #expect(drawing.words.map(\.text).contains("06:00"))
}

@Test func whereTwoNumbersWouldLieOnEachOtherTheHigherOneIsDrawn() {
    func peak(_ place: Int, _ load: Double) -> Peak {
        Peak(
            stretch: DateInterval(start: bar(place, load).start, duration: 300), load: load,
            cores: 10, goesOn: false)
    }
    let rows = [bar(50, 140), bar(55, 150), bar(100, 135), bar(143, 145)]
    let peaks = [peak(50, 140), peak(55, 150), peak(100, 135), peak(143, 145)]

    let drawing = DayChartDrawing(chart(rows, peaks: peaks), width: 564)

    #expect(drawing.peaks.map(\.words) == ["150", "135", "145"])
    // The last one is kept inside the chart.
    #expect(drawing.peaks.last?.box.maxX == 534)
}

@Test func theNoteAndTheLanternNeedRoomBeforeTheHistory() {
    // Eleven in the evening, so that the history began on the same day.
    let room = DayChartDrawing(chart(began: 600 * 80, later: 43_200), width: 564)
    let none = DayChartDrawing(chart(began: 600 * 81, later: 43_200), width: 564)

    #expect(room.note == "History starts today at 09:40.")
    #expect(room.lantern == CGPoint(x: 204, y: 93.1))
    #expect(none.note == nil)
    #expect(none.lantern == nil)
}

/// The number of a chosen peak stands on a pill, and it is drawn where another one would lie on it.
@Test func theNumberOfAChosenPeakIsDrawnBeforeAHigherOne() {
    let drawing = DayChartDrawing(LoadScene.peakSelected.content.chart, width: 564)
    #expect(drawing.peaks.map(\.isChosen) == [false, true])
    #expect(abs((drawing.peaks.last?.box.minX ?? 0) - 418.8) < 0.01)

    let rows = [bar(50, 140), bar(55, 150)]
    let peaks = [
        Peak(
            stretch: DateInterval(start: rows[0].start, duration: 600), load: 140, cores: 10,
            goesOn: false),
        Peak(
            stretch: DateInterval(start: rows[1].start, duration: 600), load: 150, cores: 10,
            goesOn: false),
    ]
    let day = LoadDay(
        rows: rows, peaks: peaks, at: Date(timeIntervalSince1970: 1_798_714_800), cores: 10)
    let chosen = day.choice(after: .peak(rows[0].start), from: nil)
    let made = DayChartDrawing(
        DayChart(day, clock: PopoverScene.clock, choice: chosen), width: 564)

    #expect(made.peaks.map(\.words) == ["140"])
}

@Test func aClickGivesThePeakOfItsNumberOrTheBarAndNothingOutsideThePlot() {
    let drawing = DayChartDrawing(LoadScene.now.content.chart, width: 564)
    let high = LoadScene.now.day.peaks[1]

    // On the number, above the plot.
    #expect(drawing.step(at: CGPoint(x: 437, y: 8)) == .peak(high.stretch.start))
    #expect(drawing.step(at: CGPoint(x: 437, y: 100)) == .bar(121))
    // The room between two bars belongs to the bar before it.
    #expect(drawing.step(at: CGPoint(x: 3.5, y: 40)) == .bar(0))
    #expect(drawing.step(at: CGPoint(x: 518.3, y: 140)) == .bar(143))
    // Right of the plot and outside the chart.
    #expect(drawing.step(at: CGPoint(x: 518.4, y: 100)) == nil)
    #expect(drawing.step(at: CGPoint(x: 560, y: 73)) == nil)
    #expect(drawing.step(at: CGPoint(x: -1, y: 100)) == nil)
    #expect(drawing.step(at: CGPoint(x: 100, y: 147)) == nil)
    #expect(drawing.step(at: CGPoint(x: 100, y: -1)) == nil)
}

/// The dashed rule of `component-charts`, at the middle of the bar under the pointer, with its words at its right and,
/// where the room ends, at its left.
@Test func theRuleFollowsThePointerFromBarToBar() throws {
    let chart = LoadScene.now.content.chart
    let drawing = DayChartDrawing(chart, width: 564)

    let pointer = try #require(drawing.pointer(at: CGPoint(x: 281, y: 50), chart: chart))
    let page = try page("component-charts", isDark: true)
    let rule = try #require(page.firstMatch(of: /<path d="M282 16V130"[^>]*stroke-dasharray="2 2"/))
    #expect(!rule.output.isEmpty)
    #expect(
        inWords(pointer.rule.part)
            == "line 1.0 [2.0, 2.0]: move 282.0,16.0, line 282.0,130.0")
    #expect(pointer.rule.colour == .accent)
    #expect(pointer.words.text == chart.pointerWords(ofBar: 78))
    #expect(pointer.words.side == .leading)
    #expect(abs(pointer.words.box.minX - 286) < 0.01)

    let late = try #require(drawing.pointer(at: CGPoint(x: 500, y: 50), chart: chart))
    #expect(late.words.side == .trailing)
    #expect(late.words.box.maxX < 500)
    #expect(drawing.pointer(at: CGPoint(x: 540, y: 50), chart: chart) == nil)
}

/// The pixels of a screen at twice the size that both parts may touch.
private func touch(_ one: DrawnPart, _ other: DrawnPart) -> Bool {
    let (a, b) = (one.pixels, other.pixels)
    return a.minX < b.maxX && b.minX < a.maxX && a.minY < b.maxY && b.minY < a.maxY
}

/// Plan 12, row 22: filled colour by colour, the chart is the same to the pixel. Each part is in one fill, and of two
/// parts that share a pixel the later one is filled later, and not with the other.
@Test(arguments: LoadScene.allCases, [440.0, 564, 709.2, 1_600])
func theFillsDrawWhatThePartsDraw(scene: LoadScene, width: Double) {
    let drawing = DayChartDrawing(scene.content.chart, width: width)

    var places: [Int] = []
    var left = drawing.fills.map { Array($0.parts) }
    for part in drawing.parts {
        // The first fill of its colour that has it next.
        guard
            let place = left.indices.first(where: {
                drawing.fills[$0].colour == part.colour && left[$0].first == part.part
            })
        else {
            Issue.record("A part is in no fill, or not in its order")
            return
        }
        left[place].removeFirst()
        places.append(place)
    }
    #expect(left.allSatisfy { $0.isEmpty })
    for later in places.indices {
        for earlier in 0..<later
        where touch(drawing.parts[earlier].part, drawing.parts[later].part) {
            #expect(places[earlier] < places[later], "parts \(earlier) and \(later)")
        }
    }
    // Some 200 parts, and a few fills.
    #expect(drawing.fills.count <= 12)
}

@Test func theDrawingOfTheDayIsMadeOnceForAChartAndAWidth() {
    let kept = KeptDayChart()
    let chart = LoadScene.now.content.chart

    #expect(kept.drawing(of: chart, width: 564).parts == DayChartDrawing(chart, width: 564).parts)
    _ = kept.drawing(of: chart, width: 564)
    // The same chart read again, as every 5 seconds.
    _ = kept.drawing(of: LoadScene.now.content.chart, width: 564)
    #expect(kept.makings == 1)

    let wider = kept.drawing(of: chart, width: 600)
    #expect(kept.makings == 2)
    #expect(wider.parts == DayChartDrawing(chart, width: 600).parts)

    let other = LoadScene.peakSelected.content.chart
    #expect(other != chart)
    let drawn = kept.drawing(of: other, width: 600)
    #expect(kept.makings == 3)
    #expect(drawn.parts == DayChartDrawing(other, width: 600).parts)
}
