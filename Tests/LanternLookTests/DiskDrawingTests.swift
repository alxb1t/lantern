import Foundation
import Testing

@testable import LanternLook

private func page(_ name: String) throws -> String {
    let file = packageFolder.appending(path: "docs/design/html/disk-\(name).dark.html")
    return try String(contentsOf: file, encoding: .utf8)
}

private func numbers(_ pattern: Regex<(Substring, Substring)>, in text: String) -> [Double] {
    text.matches(of: pattern).compactMap { Double($0.output.1) }
}

private func isNear(_ one: [Double], _ other: [Double]) -> Bool {
    one.count == other.count && zip(one, other).allSatisfy { abs($0 - $1) < 0.011 }
}

/// The bytes of the known places in the frames, and of the disk.
private let all = [21.0, 18, 12, 10, 5.8, 2.2, 0.8].map { Int($0 * 1e9) }
private let disk = 460.0e9
private let used = 374.0e9

@Test(arguments: [
    ("scanned", all), ("not-allowed", all.enumerated().filter { $0.offset != 4 }.map(\.element)),
])
func theBarsAreThoseOfTheirFrame(name: String, bytes: [Int]) throws {
    let text = try page(name)
    let width = Dimension.diskBarWidthOnPanel.points
    let known = Double(bytes.reduce(0, +))

    let upper = DiskBarDrawing.upper(
        knownShare: known / disk, otherShare: (used - known) / disk, width: width)
    #expect(
        isNear(
            [upper.known, upper.other],
            numbers(/<div style="width: ([0-9.]+)px; background/, in: text)))
    #expect(
        isNear(
            DiskBarDrawing.parts(bytes, width: width),
            numbers(/<div title="[^"]*" style="width: ([0-9.]+)px/, in: text)))

    // `M.5 1V13M81.64 1 537.5 13`: two lines, the first straight down.
    let path = try #require(text.firstMatch(of: /<path d="(M\.5 1V13[^"]*)"/))
    let written = path.output.1.matches(of: /[0-9]*\.?[0-9]+/).compactMap { Double($0.output) }
    guard
        case .outline(let steps) = DiskBarDrawing.connector(knownWidth: upper.known, width: width)
            .shape
    else {
        Issue.record("The lines are no path")
        return
    }
    let drawn = steps.flatMap { step -> [Double] in
        switch step {
        case .move(let to), .line(let to): [to.x, to.y]
        default: []
        }
    }
    // The first line goes straight down, so the frame gives no second x for it.
    #expect(isNear(written, drawn.enumerated().filter { $0.offset != 2 }.map(\.element)))
}

@Test func beforeTheFirstScanTheBarShowsWhatIsUsed() throws {
    let drawn = DiskBarDrawing.upper(
        knownShare: 0, otherShare: used / disk, width: Dimension.diskBarWidthOnPanel.points)
    #expect(
        isNear(
            [drawn.other],
            numbers(/<div style="width: ([0-9.]+)px; background/, in: try page("not-scanned"))))
}

@Test(arguments: ["scanned", "not-allowed"])
func theColumnsAreThoseOfTheirFrame(name: String) throws {
    let shares = numbers(/<th scope="col" style="width: ([0-9]+)%/, in: try page(name))
        .map { $0 / 100 }
    let places = DiskColumns.places(hasNotAllowed: name == "not-allowed", isScanning: false)
    #expect(isNear(shares, places + DiskColumns.projects))
}

@Test func whileItScansTheColumnsStayAsTheyAre() {
    #expect(DiskColumns.places(hasNotAllowed: true, isScanning: true) == DiskColumns.places)
}

/// From the list of the smallest window, 460 points at the least, to that of the frames' own: `10 months ago` in
/// semibold leaves the size its gap, `not allowed` of 63 points has its column, and the last one holds `2:31 PM` of 52.
@Test(arguments: [false, true], [false, true])
func inAnyListTheSizeAndTheAgeHaveTheirRoom(hasNotAllowed: Bool, isScanning: Bool) {
    for width in stride(from: 460.0, through: 564, by: 1) {
        let shares = DiskColumns.shares(
            DiskColumns.places(hasNotAllowed: hasNotAllowed, isScanning: isScanning),
            narrow: DiskColumns.narrowPlaces(
                hasNotAllowed: hasNotAllowed, isScanning: isScanning),
            in: width)
        let columns = shares.map { $0 * width }
        #expect(columns[2] - 86 >= 6, "a list of \(width)")
        #expect(columns[1] >= 63, "a list of \(width)")
        #expect(columns[3] >= 58, "a list of \(width)")
        // The name and its path lose little.
        #expect(shares[0] >= 0.45 && abs(shares.reduce(0, +) - 1) < 0.001)
    }
}

/// The frames' own list is no narrow one.
@Test func aListOfTheFramesKeepsTheirColumns() {
    for hasNotAllowed in [false, true] {
        let wide = DiskColumns.places(hasNotAllowed: hasNotAllowed, isScanning: false)
        let narrow = DiskColumns.narrowPlaces(hasNotAllowed: hasNotAllowed, isScanning: false)
        #expect(DiskColumns.shares(wide, narrow: narrow, in: 564) == wide)
        #expect(DiskColumns.shares(wide, narrow: narrow, in: 484) == narrow)
    }
    #expect(DiskColumns.shares(DiskColumns.projects, narrow: nil, in: 460) == DiskColumns.projects)
}

private struct Motions: Decodable {
    struct Motion: Decodable {
        let what: String
        let seconds: Double?
        let secondsPerTurn: Double?
        let secondsPerStep: Double?
        let reduceMotion: String
    }
    let motion: [Motion]
}

@Test func theMotionsAreThoseOfTheDesign() throws {
    let file = packageFolder.appending(path: "docs/design/tokens.json")
    let design = try JSONDecoder().decode(Motions.self, from: Data(contentsOf: file)).motion

    #expect(design.map(\.what) == MotionToken.allCases.map(\.rawValue))
    #expect(
        design.map { $0.seconds ?? $0.secondsPerTurn ?? $0.secondsPerStep }
            == MotionToken.allCases.map(\.seconds))
    #expect(design.map(\.reduceMotion) == MotionToken.allCases.map(\.reduced))
}

/// The flame of the file is moved and made larger by a transform, which nothing here reads.
@Test func theDrawingOnItsGroundIsThatOfTheDesign() throws {
    let design = try DesignDrawing("drawing-lantern-ground")
    let drawn = LanternDrawing.onGround

    #expect(design.parts.count == drawn.count)
    for place in [0, 1, 2, 4, 5] {
        #expect(
            inWords(DrawnPart(drawn[place].shape)) == inWords(DrawnPart(design.parts[place].shape)))
    }
    func moved(_ point: CGPoint) -> CGPoint {
        CGPoint(point.x * 2.4 + 5.4, point.y * 2.4 - 2.84)
    }
    guard case .outline(let steps) = design.parts[3].shape else {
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
    #expect(inWords(DrawnPart(.outline(large))) == inWords(DrawnPart(drawn[3].shape)))
}
