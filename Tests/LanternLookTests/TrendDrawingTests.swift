import Foundation
import Testing

@testable import LanternKit
@testable import LanternLook

/// One thing that is drawn: a box, a disc or one line, with its colour and where it is.
private struct Stroke {
    let what: String
    let places: [Double]

    /// To a hundredth of a point, as the frames have it.
    func isAt(_ other: Stroke) -> Bool {
        what == other.what && places.count == other.places.count
            && zip(places, other.places).allSatisfy { abs($0 - $1) < 0.011 }
    }
}

/// What a part draws: a path of the frames holds many boxes, or many lines.
private func strokes(_ part: DrawnPart, _ colour: String) -> [Stroke] {
    switch part.shape {
    case .box(let box, _):
        return [Stroke(what: "box \(colour)", places: [box.minX, box.minY, box.width, box.height])]
    case .disc(let centre, let radius):
        return [Stroke(what: "disc \(colour)", places: [centre.x, centre.y, radius])]
    case .outline(let steps):
        var lines: [[CGPoint]] = []
        for step in steps {
            switch step {
            case .move(let to): lines.append([to])
            case .line(let to): lines[lines.count - 1].append(to)
            default: break
            }
        }
        guard case .line(let width, let dash, _) = part.ink else {
            // A box of the frames: from its lower left to the upper left, across and down.
            return lines.map { points in
                Stroke(
                    what: "box \(colour)",
                    places: [
                        points[0].x, points[2].y, points[2].x - points[0].x,
                        points[0].y - points[2].y,
                    ])
            }
        }
        return lines.map {
            Stroke(what: "line \(width) \(dash) \(colour)", places: $0.flatMap { [$0.x, $0.y] })
        }
    }
}

/// A label as a frame writes it.
private struct FrameWords {
    let text: String
    let x: Double
    /// How much of its width lies left of `x`.
    let before: Double
    let colour: String
    let isBold: Bool
}

/// A trend in a frame.
private struct FrameTrend {
    let drawn: [Stroke]
    let words: [FrameWords]

    init(_ svg: String) throws {
        // A line of many points is written in a way of its own.
        var text = svg.replacing(/<polyline points="([^"]*)"/) { found in
            "<path d=\"M" + found.output.1.split(separator: " ").joined(separator: "L") + "\""
        }
        text.replace(/<path d="" [^>]*><\/path>/, with: "")
        let design = try DesignDrawing(svg: text)
        var drawn: [Stroke] = []
        for (colour, part) in zip(design.colours, design.parts) {
            for stroke in strokes(part, colour) {
                // The frames draw the mark of now twice: in ink, and over it lit.
                drawn.removeAll {
                    $0.places == stroke.places && $0.what.dropLast(7) == stroke.what.dropLast(7)
                }
                drawn.append(stroke)
            }
        }
        self.drawn = drawn
        words = try svg.matches(of: /<text ([^>]*)>([^<]*)<\/text>/).map { found in
            var values: [String: String] = [:]
            for value in found.output.1.matches(of: /([a-z-]+)="([^"]*)"/) {
                values[String(value.output.1)] = String(value.output.2)
            }
            #expect(values["y"] == "50")
            let anchor = values["text-anchor"] ?? "start"
            return FrameWords(
                text: String(found.output.2), x: try #require(Double(values["x"] ?? "")),
                before: anchor == "middle" ? 0.5 : anchor == "end" ? 1 : 0,
                colour: values["fill"] ?? "", isBold: values["font-weight"] == "600")
        }
    }

    var meaning: String? {
        words.map(\.text).first {
            ["line at 80%", "self-test, weekly", "hours above normal", "per week"].contains($0)
        }
    }

    /// The trend that the frame shows, taken from where its marks stand. `days` is its age while that is in days.
    func shown(days: Int, width: Double) throws -> HealthTrend {
        let meaning = try #require(meaning)
        let first = words.first { $0.text.contains(/^\d+ [A-Z][a-z]+$/) }?.text
        let month = words.first { $0.text.contains(/^[A-Z][a-z]+ \d{4}$/) }?.text
        let age: HealthTrend.Age =
            month.map { .months(left: $0) } ?? first.map { .firstWeeks(days: days, first: $0) }
            ?? .firstDay
        let weeks = month != nil ? 52 : first == nil ? 1 : (days - 1) / 7 + 1
        let marks: HealthTrend.Marks
        switch meaning {
        case "line at 80%":
            let line = drawn.first { $0.what.hasPrefix("line 1.5") }?.places
            let dot = try #require(drawn.last { $0.what.hasPrefix("disc") && $0.places[2] == 2.75 })
            // With the rule elsewhere the scale has grown, up to 100%.
            let rule = drawn.first { $0.what.hasPrefix("line 1.0 [1.0, 3.0]") }
            let high = rule?.places[1] == 25.5 ? 90.0 : 100
            let heights =
                line.map { places in stride(from: 1, to: places.count, by: 2).map { places[$0] } }
                ?? [dot.places[1]]
            marks = .line(
                heights.enumerated().map {
                    .init(ago: heights.count - 1 - $0, value: 74 + (38 - $1) * (high - 74) / 35)
                }, limit: 80)
        case "self-test, weekly": marks = .ticks(Array(repeating: true, count: weeks))
        default:
            let unit = meaning == "per week" ? 8.0 : 6
            var values = [Double](repeating: 0, count: weeks)
            for box in drawn where box.what.hasPrefix("box") {
                let place = Int((box.places[0] / (width / 52)).rounded()) - (52 - weeks)
                values[place] = box.places[3] / unit
            }
            marks =
                meaning == "per week" ? .reports(values.map { Int($0) }) : .hours(values)
        }
        return HealthTrend(marks: marks, age: age, meaning: meaning, label: "")
    }
}

private func trends(_ file: String) throws -> [FrameTrend] {
    let path = packageFolder.appending(path: "docs/design/html/\(file).html")
    let page = try String(contentsOf: path, encoding: .utf8)
    return try page.matches(of: /<svg role="img" aria-label="Trend".*?<\/svg>/).map {
        try FrameTrend(String($0.output))
    }
}

/// Holds the drawing against that of the frame. The light files have the colours of the light look.
private func expect(
    _ frame: FrameTrend, isDrawnFor trend: HealthTrend, isDark: Bool, width: Double
) throws {
    func colour(_ token: ColourToken) -> String { written(isDark ? token.dark : token.light) }
    let drawing = TrendDrawing(trend, width: width)

    let drawn = drawing.parts.flatMap { strokes($0.part, colour($0.colour)) }
    #expect(drawn.count == frame.drawn.count)
    for stroke in frame.drawn {
        #expect(drawn.contains { $0.isAt(stroke) }, "\(stroke.what) \(stroke.places)")
    }
    // The disc lies under all, and the baseline over all.
    #expect(drawn.first?.what == frame.drawn.first?.what)
    #expect(drawn.last?.what == frame.drawn.last?.what)

    #expect(drawing.words.count == frame.words.count)
    for words in frame.words {
        let own = try #require(drawing.words.first { $0.text == words.text }, "\(words.text)")
        // The date stands on a full point in the frames.
        #expect(abs(own.left(width: 30) - (words.x - words.before * 30)) < 0.51, "\(words.text)")
        #expect(colour(own.colour) == words.colour)
        #expect(own.isNow == words.isBold)
    }
}

/// The frames of the view have a line for the memory, which plan 06 replaces with bars.
@Test(
    arguments: ["health-now", "health-all-is-well", "health-first-day"], [true, false])
func aTrendIsThatOfTheViewsFrame(frame: String, isDark: Bool) throws {
    let file = "\(frame).\(isDark ? "dark" : "light")"
    let shown = try trends(file).filter { $0.meaning != nil }
    try #require(shown.count >= 4)
    for one in shown {
        // Crash reports go back 30 days from the first day.
        try expect(
            one, isDrawnFor: try one.shown(days: 31, width: 196), isDark: isDark, width: 196)
    }
}

@Test(arguments: [true, false])
func theTrendAtThreeAgesIsThatOfTheComponents(isDark: Bool) throws {
    let shown = try trends("component-charts.\(isDark ? "dark" : "light")")
    try #require(shown.count == 6)
    for one in shown {
        try expect(one, isDrawnFor: try one.shown(days: 7, width: 180), isDark: isDark, width: 180)
    }
}

private func drawing(
    _ marks: HealthTrend.Marks, age: HealthTrend.Age = .months(left: "Dec 2025")
) -> TrendDrawing {
    TrendDrawing(HealthTrend(marks: marks, age: age, meaning: "per week", label: ""))
}

private func line(_ values: [(Int, Double)], age: HealthTrend.Age) -> TrendDrawing {
    drawing(.line(values.map { .init(ago: $0.0, value: $0.1) }, limit: 80), age: age)
}

private func strokes(of drawing: TrendDrawing, _ colour: ColourToken) -> [Stroke] {
    drawing.parts.filter { $0.colour == colour }.flatMap { strokes($0.part, "") }
}

@Test(arguments: [(2, 9.0), (7, 54.0), (10, 54.0), (55, 54.0)])
func inTheFirstWeeksTheLineTakes57PointsAtTheMost(days: Int, length: Double) {
    let made = line([(days - 1, 80), (0, 80)], age: .firstWeeks(days: days, first: "2 Nov"))
    let places = strokes(of: made, .chartInk)[0].places
    #expect(abs(places[2] - places[0] - length) < 1e-9)
    #expect(places[2] == 192.5)
}

@Test func aValueOutsideTheScaleMakesItGrowAndTheRuleGoesWithIt() {
    // The scale goes on to the full ten: from 60 to 100 percent.
    let made = line([(2, 93), (1, 66), (0, 80)], age: .firstWeeks(days: 3, first: "24 Dec"))
    #expect(
        strokes(of: made, .chartInk)[0].places.enumerated().filter { $0.offset % 2 == 1 }
            .map(\.element) == [9.125, 32.75, 20.5])
    #expect(strokes(of: made, .lineScale)[0].places == [0, 21.5, 196, 21.5])
}

@Test func aValueWithinTheScaleLeavesItAsItIs() {
    let made = line([(1, 90), (0, 74)], age: .firstWeeks(days: 2, first: "25 Dec"))
    #expect(strokes(of: made, .chartInk)[0].places == [183.5, 3, 192.5, 38])
}

@Test func aWeekWithoutATickIsAGapAndAMissingLastTickHasNoDisc() {
    let made = drawing(.ticks([true, false, true, false]))
    let pitch = 196.0 / 52
    #expect(strokes(of: made, .chartInk).map { $0.places[0] } == [195 - 3 * pitch, 195 - pitch])
    #expect(strokes(of: made, .textPrimary).isEmpty)
    #expect(strokes(of: made, .chartNow).isEmpty)
}

@Test func aLastWeekWithoutAReadingHasNoBarNoDotAndNoDisc() {
    let made = drawing(.hours([1, nil]))
    #expect(strokes(of: made, .chartInk).count == 1)
    #expect(strokes(of: made, .textPrimary).isEmpty)
    #expect(strokes(of: made, .chartNow).isEmpty)
}

/// An hour is 6 points and a report 8, until the highest bar would pass 30.
@Test(
    arguments: [
        (HealthTrend.Marks.hours([2.5, 5]), [15.0, 30]), (.hours([5, 10]), [15, 30]),
        (.reports([1, 3]), [8, 24]), (.reports([6, 12]), [15, 30]),
    ])
func theHighestBarIs30Points(marks: HealthTrend.Marks, heights: [Double]) {
    let made = drawing(marks)
    let bars = strokes(of: made, .chartInk) + strokes(of: made, .textPrimary)
    #expect(bars.map { $0.places[3] } == heights)
}

/// However little it is beside the highest: a last week of an hour beside one of 100, say.
@Test(
    arguments: [
        (HealthTrend.Marks.hours([100, 1]), [30.0, 2]), (.hours([168, 0.25]), [30, 2]),
        (.reports([44, 1]), [30, 2]), (.hours([1, 168]), [2, 30]),
    ])
func aBarAboveZeroCanBeSeen(marks: HealthTrend.Marks, heights: [Double]) {
    let made = drawing(marks)
    let bars = strokes(of: made, .chartInk) + strokes(of: made, .textPrimary)
    #expect(zip(bars, heights).allSatisfy { abs($0.places[3] - $1) < 1e-9 })
    #expect(bars.count == 2)
    // It stands on the baseline, with the disc of now at its head.
    #expect(bars.map { $0.places[1] + $0.places[3] } == [38, 38])
    #expect(strokes(of: made, .chartNow).map { $0.places[1] } == [38 - heights[1]])
}

/// The first day stands under the start of the short line, and ends no further right than 166.
@Test(arguments: [(2, 136.0), (7, 123.5), (55, 123.5)])
func theFirstDayStandsUnderTheStartOfTheLine(days: Int, left: Double) throws {
    let made = drawing(.ticks([true]), age: .firstWeeks(days: days, first: "20 Dec"))
    let date = try #require(made.words.first { $0.text == "20 Dec" })
    #expect(abs(date.left(width: 30) - left) < 1e-9)
}

/// `docs/design/tokens.json`, as far as it speaks of the trends.
private struct TrendTokens: Decodable {
    struct Chart: Decodable {
        struct Trend: Decodable {
            let size: [Double]
            let spanMonths: Int
            let nowDiscRadius: Double
        }
        let trend: Trend
    }
    let chart: Chart
}

@Test func theFiguresOfATrendAreThoseOfTheDesign() throws {
    let file = packageFolder.appending(path: "docs/design/tokens.json")
    let trend = try JSONDecoder().decode(TrendTokens.self, from: Data(contentsOf: file)).chart.trend
    #expect(trend.size == [TrendDrawing.width, TrendDrawing.height])
    #expect(trend.nowDiscRadius == TrendDrawing.nowDiscRadius)
    // A year, a mark a week.
    #expect(trend.spanMonths == 12)
    #expect(HealthTrend.weeks == 52)
}
