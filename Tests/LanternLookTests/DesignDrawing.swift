import Foundation
import Testing

@testable import LanternLook

/// A drawing as a file in `docs/design/icons/` has it: only what those files use of SVG is read.
struct DesignDrawing {
    let parts: [DrawnPart]
    /// The parts of its mask, when it has one.
    let mask: [DrawnPart]

    init(_ name: String) throws {
        let file = packageFolder.appending(path: "docs/design/icons/\(name).svg")
        var text = try String(contentsOf: file, encoding: .utf8)
        text.replace(/<metadata.*?<\/metadata>/.dotMatchesNewlines(), with: "")
        let defined = text.firstMatch(of: /<defs>.*?<\/defs>/.dotMatchesNewlines())
        mask = try defined.map { try Self.parts(in: String($0.output)) } ?? []
        if let defined { text.removeSubrange(defined.range) }
        parts = try Self.parts(in: text)
        try #require(!parts.isEmpty)
    }

    private static func parts(in text: String) throws -> [DrawnPart] {
        try text.matches(of: /<(path|rect|circle)\s([^>]*?)\/?>/).map { element in
            var values: [String: String] = [:]
            for value in element.2.matches(of: /([a-z0-9-]+)="([^"]*)"/) {
                values[String(value.1)] = String(value.2)
            }
            func number(_ name: String) throws -> Double {
                try #require(Double(values[name] ?? "0"))
            }
            let shape: DrawnPart.Shape
            switch element.1 {
            case "rect":
                let box = CGRect(
                    x: try number("x"), y: try number("y"), width: try number("width"),
                    height: try number("height"))
                shape = .box(box, corner: try number("rx"))
            case "circle":
                shape = .disc(CGPoint(try number("cx"), try number("cy")), radius: try number("r"))
            default:
                var path = PathText(try #require(values["d"]))
                shape = .outline(try path.steps())
            }
            guard values["fill"] == "none" else { return DrawnPart(shape) }
            #expect(values["stroke-linecap"] == "round")
            let dash = (values["stroke-dasharray"] ?? "").split(separator: " ").compactMap {
                Double($0)
            }
            return DrawnPart(shape, .line(width: try number("stroke-width"), dash: dash))
        }
    }
}

/// The text of a path: letters, each with its numbers. A small letter counts from where the last one ended.
private struct PathText {
    private var pieces: ArraySlice<Substring>
    private var here = CGPoint.zero

    init(_ text: String) {
        pieces = text.matches(of: /[A-Za-z]|-?(\d+(\.\d+)?|\.\d+)/).map(\.output.0)[...]
    }

    mutating func steps() throws -> [DrawnPart.Step] {
        var steps: [DrawnPart.Step] = []
        while let letter = pieces.popFirst() {
            let isRelative = letter.first?.isLowercase == true
            let origin = isRelative ? here : .zero
            switch letter.uppercased() {
            case "M": steps.append(.move(try point(from: origin)))
            case "L": steps.append(.line(try point(from: origin)))
            case "H":
                here = CGPoint(origin.x + (try number()), here.y)
                steps.append(.line(here))
            case "V":
                here = CGPoint(here.x, origin.y + (try number()))
                steps.append(.line(here))
            case "C":
                let first = try point(from: origin)
                let second = try point(from: origin)
                steps.append(.curve(first, second, to: try point(from: origin)))
            case "A":
                let start = here
                let radius = try number()
                // As high as wide, not turned, the short way or half, and clockwise.
                for expected in [radius, 0, 0, 1] { #expect(try number() == expected) }
                let end = try point(from: origin)
                #expect(abs(hypot(end.x - start.x, end.y - start.y) - 2 * radius) < 1e-9)
                steps.append(.halfCircle(end))
            case "Z": steps.append(.close)
            default: Issue.record("A path has a \(letter), which nothing here reads")
            }
        }
        return steps
    }

    private mutating func number() throws -> Double {
        try #require(pieces.popFirst().flatMap { Double($0) })
    }

    private mutating func point(from origin: CGPoint) throws -> CGPoint {
        here = CGPoint(origin.x + (try number()), origin.y + (try number()))
        return here
    }
}

/// A part in words, to a thousandth of a point: two ways to add up one number may differ in its last digit.
func inWords(_ part: DrawnPart) -> String {
    func words(_ number: Double) -> String { String((number * 1_000).rounded() / 1_000) }
    func words(_ point: CGPoint) -> String { "\(words(point.x)),\(words(point.y))" }
    let ink =
        switch part.ink {
        case .filled: "filled"
        case .line(let width, let dash): "line \(words(width)) \(dash)"
        }
    let shape =
        switch part.shape {
        case .box(let box, let corner):
            "box \(words(box.origin)) \(words(box.width)) x \(words(box.height)) corner \(words(corner))"
        case .disc(let centre, let radius): "disc \(words(centre)) radius \(words(radius))"
        case .outline(let steps):
            steps.map { step in
                switch step {
                case .move(let to): "move \(words(to))"
                case .line(let to): "line \(words(to))"
                case .halfCircle(let to): "half a circle \(words(to))"
                case .curve(let first, let second, let to):
                    "curve \(words(first)) \(words(second)) \(words(to))"
                case .close: "close"
                }
            }.joined(separator: ", ")
        }
    return "\(ink): \(shape)"
}
