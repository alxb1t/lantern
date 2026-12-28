import Foundation
import Testing

@testable import LanternLook

private struct Tokens: Decodable {
    struct Drawing: Decodable {
        let stroke: Double
        let color: String
        let files: [String: [Double]]
    }
    struct Day: Decodable {
        let size: [Double]
        let plot: [Double]
        let bars: Int
        let minutesPerBar: Int
        let barWidth: Double
        let pitch: Double
        let pointsPerLoadUnit: Double
        let scale: [Double]
        let nowDiscRadius: Double
    }
    struct Charts: Decodable { let day24: Day }

    let drawing: Drawing
    let chart: Charts

    static func read() throws -> Self {
        // The other charts of the file have other keys: only what is asked for is read.
        let file = packageFolder.appending(path: "docs/design/tokens.json")
        return try JSONDecoder().decode(Self.self, from: Data(contentsOf: file))
    }
}

@Test func theSmallDrawingIsThatOfTheDesign() throws {
    let tokens = try Tokens.read().drawing

    #expect(LanternDrawing.stroke == tokens.stroke)
    #expect(tokens.color == ColourToken.drawingLine.rawValue)
    #expect(
        tokens.files["drawing-lantern.svg"]
            == [Double(LanternDrawing.size.width), Double(LanternDrawing.size.height)])

    // The file draws its flame larger by a transform, which nothing here reads: it is left out of the comparison.
    let design = try DesignDrawing("drawing-lantern").parts.map { inWords(DrawnPart($0.shape)) }
    let drawn = LanternDrawing.parts.map { inWords(DrawnPart($0.shape)) }
    #expect(design.count == drawn.count)
    for place in [0, 1, 2, 4] { #expect(drawn[place] == design[place]) }
}

/// The flame of the file, as `translate(-8.6 -2.84) scale(2.4)` moves it.
@Test func itsFlameIsThatOfTheFileMadeLarger() throws {
    func moved(_ point: CGPoint) -> CGPoint {
        CGPoint(point.x * 2.4 - 8.6, point.y * 2.4 - 2.84)
    }
    guard case .outline(let steps) = try DesignDrawing("drawing-lantern").parts[3].shape else {
        Issue.record("The flame is no path")
        return
    }
    let large = steps.map { step -> DrawnPart.Step in
        switch step {
        case .move(let to): .move(moved(to))
        case .line(let to): .line(moved(to))
        case .halfCircle(let to): .halfCircle(moved(to))
        case .curve(let first, let second, let to):
            .curve(moved(first), moved(second), to: moved(to))
        case .close: .close
        }
    }

    #expect(
        inWords(DrawnPart(.outline(large))) == inWords(DrawnPart(LanternDrawing.parts[3].shape)))
}

@Test func theDayChartHasTheFiguresOfTheDesign() throws {
    let day = try Tokens.read().chart.day24
    let plot = day.size[0] - DayChartDrawing.roomAtRight

    #expect(DayChartDrawing.height == day.size[1])
    #expect(abs(plot - day.plot[0]) < 1e-9)
    #expect(DayChartDrawing.plotHeight == day.plot[1])
    #expect(day.bars == 144 && day.minutesPerBar == 10)
    #expect(abs(plot / 144 - day.pitch) < 1e-9)
    #expect(abs(plot / 144 * 2 / 3 - day.barWidth) < 1e-9)
    #expect(DayChartDrawing.plotHeight / day.scale[1] == day.pointsPerLoadUnit)
    #expect(DayChartDrawing.nowDiscRadius == day.nowDiscRadius)
}
