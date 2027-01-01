import Foundation
import Testing

@testable import LanternKit
@testable import LanternLook

/// A chart of a row in a frame: its bars with their colour, and its line.
private struct FrameChart {
    var bars: [Mark] = []
    var line: (colour: String, path: String)?

    init(_ svg: Substring) throws {
        for path in svg.matches(of: /<path d="([^"]*)" (fill|stroke)="([^"]*)"/) {
            let colour = String(path.output.3)
            if path.output.2 == "stroke" {
                line = (colour, String(path.output.1))
                continue
            }
            for bar in path.output.1.matches(of: /M([\d.]+) ([\d.]+)V([\d.]+)h([\d.]+)/) {
                let x = try #require(Double(bar.output.1))
                let base = try #require(Double(bar.output.2))
                let top = try #require(Double(bar.output.3))
                let width = try #require(Double(bar.output.4))
                let mark = Mark(colour, CGRect(x: x, y: top, width: width, height: base - top))
                // The frames draw the bar of now twice: in ink, and over it lit.
                bars.removeAll { $0.places == mark.places }
                bars.append(mark)
            }
        }
    }
}

private func charts(_ frame: String, isDark: Bool) throws -> [FrameChart] {
    let file = "docs/design/html/\(frame).\(isDark ? "dark" : "light").html"
    let page = try String(contentsOf: packageFolder.appending(path: file), encoding: .utf8)
    return try page.matches(of: /<svg role="img" aria-label="CPU use by [^"]*"(.*?)<\/svg>/)
        .map { try FrameChart($0.output.1) }
}

private let frames = ["hogs-processes", "hogs-7-days", "hogs-first-day"]

/// The height of each bar is taken from the frame, as a share of the highest that can be. Where it stands, how wide it
/// is and how it is coloured is what is tried.
@Test(arguments: frames, [true, false])
func theChartOfARowIsThatOfItsFrame(frame: String, isDark: Bool) throws {
    func colour(_ part: ColouredPart) -> String {
        written(isDark ? part.colour.dark : part.colour.light)
    }
    let charts = try charts(frame, isDark: isDark)
    #expect(charts.count == (frame == "hogs-first-day" ? 7 : 12))
    let stretches = frame == "hogs-7-days" ? 21 : 24
    for chart in charts {
        var bars = [Double?](repeating: nil, count: stretches)
        for bar in chart.bars {
            let place = Int((bar.places[0] / (RowChartDrawing.width / Double(stretches))).rounded())
            let height = bar.places[3] - bar.places[1]
            // The lowest is that of no use.
            bars[place] = height < 0.801 ? 0 : height / 14
        }

        let parts = RowChartDrawing.parts(of: bars, isLit: true)

        let drawn = parts.compactMap { part -> Mark? in
            guard case .box(let box, _) = part.part.shape else { return nil }
            return Mark(colour(part), box)
        }
        #expect(drawn.count == chart.bars.count)
        for (one, other) in zip(drawn, chart.bars.sorted { $0.places[0] < $1.places[0] }) {
            #expect(one == other, "\(one.colour) \(one.places) for \(other.colour) \(other.places)")
        }
        let line = try #require(parts.last)
        #expect(chart.line?.colour == colour(line))
        #expect(chart.line?.path == "M0 15.5H72")
        #expect(inWords(line.part) == "line 1.0 []: move 0.0,15.5, line 72.0,15.5")
    }
}

@Test func theBusiestBarIsFullAndOneWithoutUseIsTheLowest() {
    let parts = RowChartDrawing.parts(of: [nil, 0, 0.5, 1], isLit: true)
    let boxes = parts.compactMap { part -> CGRect? in
        guard case .box(let box, _) = part.part.shape else { return nil }
        return box
    }
    #expect(boxes.map(\.height) == [0.8, 7, 14])
    #expect(boxes.map(\.maxY) == [15, 15, 15])
    #expect(parts.map(\.colour) == [.chartInk, .chartInk, .textPrimary, .lineScale])
}

@Test func withoutDataNoBarIsLit() {
    let parts = RowChartDrawing.parts(of: [1, 1], isLit: false)
    #expect(parts.map(\.colour) == [.chartInk, .chartInk, .lineScale])
}

/// Plan 12, row 22: the bars of a row are filled colour by colour, and its line after them.
@Test func aRowIsThreeFillsAtTheMost() {
    let parts = RowChartDrawing.parts(of: Array(repeating: 0.5, count: 24), isLit: true)
    let fills = Fill.of(parts)

    #expect(fills.map(\.colour) == [.chartInk, .textPrimary, .lineScale])
    #expect(fills.flatMap(\.parts) == parts.map(\.part))
}
