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
    let ink = written(isDark ? ColourToken.chartInk.dark : ColourToken.chartInk.light)
    let litPlaces = expected.filter { $0.colour == lit }.map(\.places)
    expected.removeAll { $0.colour == ink && litPlaces.contains($0.places) }
    #expect(drawn.count == expected.count)
    for (one, other) in zip(inOrder(drawn), inOrder(expected)) {
        #expect(one == other, "\(one.colour) \(one.places) for \(other.colour) \(other.places)")
    }

    // The line of the cores, the baseline and the ticks.
    let lines = drawing.parts.filter { !isFilled($0.part) }
    let designLines = zip(frame.colours, frame.parts).filter { !isFilled($0.1) }
    #expect(lines.map { inWords($0.part) } == designLines.map { inWords($0.1) })
    #expect(lines.map(colour) == designLines.map(\.0))
}

/// The words of the axis, of the line of the cores and of the peaks stand where the frame has them.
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

@Test func aboveTwiceTheCoresTheScaleGrows() {
    let low = boxes(DayChartDrawing(chart([bar(0, 20)]), width: 564))
    let high = boxes(DayChartDrawing(chart([bar(0, 40), bar(1, 20)]), width: 564))

    // The bar of 20 is cut in two at the line of the cores.
    #expect(low.map(\.minY) == [72, 18])
    #expect(high.map(\.minY) == [99, 18, 99, 72])
}

@Test func eightCoresHaveTheirLineAsHighAsTen() {
    let drawing = DayChartDrawing(chart([bar(0, 16)], cores: 8), width: 564)

    #expect(boxes(drawing).map(\.minY) == [72, 18])
    #expect(drawing.words.first?.text == "8 cores")
}

@Test func withoutCoresThereIsNoLineOfThem() {
    let drawing = DayChartDrawing(chart(cores: nil), width: 564)

    #expect(drawing.words.map(\.text).contains { $0.hasSuffix("cores") } == false)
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
    let rows = [bar(50, 12), bar(55, 15), bar(100, 11), bar(143, 13)]
    let peaks = [peak(50, 12), peak(55, 15), peak(100, 11), peak(143, 13)]

    let drawing = DayChartDrawing(chart(rows, peaks: peaks), width: 564)

    #expect(drawing.peaks.map(\.words) == ["15.0", "11.0", "13.0"])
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
