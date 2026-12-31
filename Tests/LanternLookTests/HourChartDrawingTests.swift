import Foundation
import LanternPretend
import Testing

@testable import LanternKit
@testable import LanternLook

/// A drawing in the popover of a frame, by what VoiceOver says of it.
func popoverDrawing(_ label: String, in frame: String, isDark: Bool) throws -> DesignDrawing {
    let file = "docs/design/html/popover-\(frame).\(isDark ? "dark" : "light").html"
    let page = try String(contentsOf: packageFolder.appending(path: file), encoding: .utf8)
    let start = try #require(page.range(of: "<svg role=\"img\" aria-label=\"\(label)\""))
    let end = try #require(page[start.upperBound...].range(of: "</svg>"))
    return try DesignDrawing(svg: String(page[start.lowerBound..<end.lowerBound]))
}

/// The chart of a state.
private func chart(_ scene: PopoverScene) throws -> [ColouredPart] {
    let overview = scene.overview
    return HourChartDrawing.parts(
        of: .lastHour(try #require(overview.lastHour), and: try #require(overview.now)))
}

/// One box or disc: its colour, its left, top, width and bottom. The frames round where a bar ends, not how high it is.
struct Mark {
    let colour: String
    let places: [Double]

    init(_ colour: String, _ box: CGRect) {
        self.colour = colour
        places = [box.minX, box.minY, box.width, box.maxY]
    }

    /// To a hundredth of a point, as the frames have it.
    static func == (one: Mark, other: Mark) -> Bool {
        one.colour == other.colour
            && zip(one.places, other.places).allSatisfy { abs($0 - $1) < 0.011 }
    }
}

func box(round centre: CGPoint, _ radius: Double) -> CGRect {
    CGRect(x: centre.x - radius, y: centre.y - radius, width: 2 * radius, height: 2 * radius)
}

/// The frames draw all bars of one colour as one path, with a small box for each.
func marks(_ design: DesignDrawing) -> [Mark] {
    zip(design.colours, design.parts).flatMap { colour, part -> [Mark] in
        switch part.shape {
        case .disc(let centre, let radius): return [Mark(colour, box(round: centre, radius))]
        case .box(let box, _): return [Mark(colour, box)]
        case .outline(let steps):
            guard part.ink == .filled else { return [] }
            let points = steps.compactMap { step -> CGPoint? in
                switch step {
                case .move(let point), .line(let point): point
                default: nil
                }
            }
            return stride(from: 0, to: points.count, by: 4).map { first in
                let (corner, opposite) = (points[first], points[first + 2])
                return Mark(
                    colour,
                    CGRect(
                        x: corner.x, y: opposite.y, width: opposite.x - corner.x,
                        height: corner.y - opposite.y))
            }
        }
    }
}

@Test(arguments: [PopoverScene.normal, .warnings, .allIsWell, .onBattery], [true, false])
func theHourChartIsThatOfItsFrame(scene: PopoverScene, isDark: Bool) throws {
    let design = try popoverDrawing("Load, last hour", in: scene.rawValue, isDark: isDark)
    let parts = try chart(scene)

    let drawn = parts.compactMap { part -> Mark? in
        let colour = written(isDark ? part.colour.dark : part.colour.light)
        return switch part.part.shape {
        case .box(let box, _): Mark(colour, box)
        case .disc(let centre, let radius): Mark(colour, box(round: centre, radius))
        case .outline: nil
        }
    }
    // The frames draw the bar of now a second time, over one in the colour of the others.
    let ink = written(isDark ? ColourToken.chartInk.dark : ColourToken.chartInk.light)
    var expected = marks(design)
    let now = try #require(expected.lastIndex { $0.colour == ink && $0.places[0] == 81.2 })
    expected.remove(at: now)
    #expect(drawn.count == expected.count)
    for mark in expected { #expect(drawn.contains { $0 == mark }, "\(mark)") }

    // The line of the limit and the base are the last, over all.
    let lines = try #require(parts.last)
    #expect(inWords(lines.part) == inWords(try #require(design.parts.last)))
    #expect(written(isDark ? lines.colour.dark : lines.colour.light) == design.colours.last)
}

private func boxes(_ loads: [Double?], cores: Int = 10) -> [CGRect] {
    HourChartDrawing.parts(of: LoadBars(loads: loads, cores: cores)).compactMap {
        guard case .box(let box, _) = $0.part.shape else { return nil }
        return box
    }
}

@Test func aGapInTheHourIsEmpty() {
    #expect(boxes([2, nil, 4]).map(\.minX) == [0, 56])
}

/// Above twice the cores it grows to its highest bar, as that of the day does (plan 10, D5).
@Test func theScaleOfTheHourGrows() {
    // A plot of 25 for a load of 40: each of the two high bars is cut in two at the line.
    let bars = boxes([20, 40, 1])
    #expect(bars.map(\.minY) == [19.75, 13.5, 19.75, 1, 25.375])
    #expect(bars.map(\.height) == [6.25, 6.25, 6.25, 18.75, 0.625])
}

@Test func theScaleGoesWithTheCores() {
    #expect(boxes([12, 1], cores: 24).first?.height == 6.25)
}

/// `docs/design/tokens.json`, as far as it speaks of this chart, and of the panels.
private struct PartsInTokens: Decodable {
    struct Charts: Decodable { let hour: Hour }
    struct Hour: Decodable {
        let size: [Double]
        let bars: Int
        let minutesPerBar: Int
        let pointsPerLoadUnit: Double
        let nowDiscRadius: Double
    }
    struct Panel: Decodable {
        struct Colours: Decodable {
            let fill: String
            let edge: String
            let hover: String?
            let pressed: String?
        }
        let window: Colours
        let popoverRow: Colours
        let edgeAtWatch: String
        let edgeAtWarn: String
        let radius: Double
    }
    let chart: Charts
    let panel: Panel

    static func read() throws -> Self {
        let file = packageFolder.appending(path: "docs/design/tokens.json")
        return try JSONDecoder().decode(Self.self, from: Data(contentsOf: file))
    }
}

@Test func theHourChartIsThatOfTheTokens() throws {
    let hour = try PartsInTokens.read().chart.hour
    #expect(hour.size == [HourChartDrawing.width, HourChartDrawing.height])
    #expect(hour.pointsPerLoadUnit == HourChartDrawing.pointsPerLoad)
    #expect(hour.nowDiscRadius == HourChartDrawing.nowDiscRadius)

    // As many bars, of as many minutes: an hour before the end of the chart is its start.
    let now = try #require(PopoverScene.normal.overview.now)
    let row = Minute(start: now.date - 86_400, end: now.date, load: 5, cores: 10)
    #expect(LoadBars.lastHour([row], and: now).loads.count == hour.bars)
    #expect(hour.bars * hour.minutesPerBar == 60)
}

@Test func thePanelsAreThoseOfTheTokens() throws {
    let panel = try PartsInTokens.read().panel
    #expect(panel.radius == Dimension.radiusPanel.points)
    for (kind, design) in [(PanelKind.inWindow, panel.window), (.rowOfPopover, panel.popoverRow)] {
        #expect(kind.fill().rawValue == design.fill)
        #expect(kind.fill(isHovered: true).rawValue == design.hover ?? design.fill)
        #expect(
            kind.fill(isHovered: true, isPressed: true).rawValue == design.pressed ?? design.fill)
        #expect(kind.edge(nil).rawValue == design.edge)
        #expect(kind.edge(.ok).rawValue == design.edge)
        #expect(kind.edge(.watch).rawValue == panel.edgeAtWatch)
        #expect(kind.edge(.warn).rawValue == panel.edgeAtWarn)
    }
}
