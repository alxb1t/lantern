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

extension CGPoint {
    init(_ x: Double, _ y: Double) { self.init(x: x, y: y) }
}
