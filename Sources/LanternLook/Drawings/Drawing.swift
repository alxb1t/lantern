import Foundation

/// One part of a drawing of the design, in points from its top left (`docs/design/SPEC.md`, section 13).
public struct DrawnPart: Equatable, Sendable {
    public enum Shape: Equatable, Sendable {
        case box(CGRect, corner: Double)
        case disc(CGPoint, radius: Double)
        case outline([Step])
    }

    public enum Step: Equatable, Sendable {
        case move(CGPoint)
        case line(CGPoint)
        /// Half a circle, clockwise, to the point across.
        case halfCircle(CGPoint)
        case curve(CGPoint, CGPoint, to: CGPoint)
        case close
    }

    public enum Ink: Equatable, Sendable {
        case filled
        /// A line of this width, with round ends or cut straight. It may be broken: so long a dash, so long a gap.
        case line(width: Double, dash: [Double] = [], hasRoundEnds: Bool = true)
    }

    public let shape: Shape
    public let ink: Ink

    init(_ shape: Shape, _ ink: Ink = .filled) {
        self.shape = shape
        self.ink = ink
    }

    static func box(
        _ x: Double, _ y: Double, _ width: Double, _ height: Double, corner: Double = 0
    ) -> DrawnPart {
        DrawnPart(.box(CGRect(x: x, y: y, width: width, height: height), corner: corner))
    }
}

/// A part with its colour.
struct ColouredPart: Equatable, Sendable {
    let part: DrawnPart
    let colour: ColourToken
}

/// Parts of one colour that are filled at once.
struct Fill: Equatable, Sendable {
    let colour: ColourToken
    var parts: [DrawnPart]
}

extension Fill {
    /// The parts of a chart in few fills, the lowest first, which draw what the parts draw one by one (plan 12, row
    /// 22). A part joins the first fill of its colour that comes after every fill with a part under it: so two parts
    /// that share a pixel stay two fills, the lower one first, and the edge between them is drawn as it was.
    static func of(_ parts: [ColouredPart]) -> [Fill] {
        var fills: [Fill] = []
        var drawn: [(pixels: CGRect, fill: Int)] = []
        for part in parts {
            let pixels = part.part.pixels
            var first = 0
            for under in drawn where under.fill >= first && under.pixels.overlaps(pixels) {
                first = under.fill + 1
            }
            let found = fills.indices.dropFirst(first).first { fills[$0].colour == part.colour }
            let fill = found ?? fills.count
            if found == nil { fills.append(Fill(colour: part.colour, parts: [])) }
            fills[fill].parts.append(part.part)
            drawn.append((pixels, fill))
        }
        return fills
    }
}

extension CGRect {
    /// Whether the two have some of the room in common: a common edge is none.
    fileprivate func overlaps(_ other: CGRect) -> Bool {
        minX < other.maxX && other.minX < maxX && minY < other.maxY && other.minY < maxY
    }
}

extension DrawnPart {
    /// The pixels that it may touch on a screen at twice the size, counted in those pixels. It is right for what the
    /// charts are made of: boxes, discs and straight lines.
    var pixels: CGRect {
        let bounds: CGRect
        switch shape {
        case .box(let box, _): bounds = box
        case .disc(let centre, let radius):
            bounds = CGRect(
                x: centre.x - radius, y: centre.y - radius, width: 2 * radius, height: 2 * radius)
        case .outline(let steps):
            let points = steps.flatMap { step -> [CGPoint] in
                switch step {
                case .move(let point), .line(let point), .halfCircle(let point): [point]
                case .curve(let first, let second, let end): [first, second, end]
                case .close: []
                }
            }
            let across = points.map(\.x)
            let down = points.map(\.y)
            bounds = CGRect(
                x: across.min() ?? 0, y: down.min() ?? 0,
                width: (across.max() ?? 0) - (across.min() ?? 0),
                height: (down.max() ?? 0) - (down.min() ?? 0))
        }
        var reach = 0.0
        if case .line(let width, _, _) = ink { reach = width / 2 }
        // A thousandth of a pixel is what the reckoning may be off by.
        let left = ((Double(bounds.minX) - reach) * 2 + 0.001).rounded(.down)
        let right = ((Double(bounds.maxX) + reach) * 2 - 0.001).rounded(.up)
        let top = ((Double(bounds.minY) - reach) * 2 + 0.001).rounded(.down)
        let bottom = ((Double(bounds.maxY) + reach) * 2 - 0.001).rounded(.up)
        return CGRect(x: left, y: top, width: right - left, height: bottom - top)
    }
}

extension CGPoint {
    init(_ x: Double, _ y: Double) { self.init(x: x, y: y) }
}
