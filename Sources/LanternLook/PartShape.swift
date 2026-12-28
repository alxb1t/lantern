import SwiftUI

/// One part of a drawing, to be filled with its colour: a line is a shape as wide as it is drawn.
struct PartShape: Shape {
    let part: DrawnPart
    /// How large the drawing is, against its grid.
    var scale = 1.0
    /// How a line of it turns a corner.
    var lineJoin = CGLineJoin.miter

    nonisolated func path(in frame: CGRect) -> Path {
        let outline = Path(part.path)
        let shape =
            switch part.ink {
            case .filled: outline
            case .line(let width, let dash, let hasRoundEnds):
                outline.strokedPath(
                    StrokeStyle(
                        lineWidth: width, lineCap: hasRoundEnds ? .round : .butt,
                        lineJoin: lineJoin, dash: dash.map { CGFloat($0) }))
            }
        return shape.applying(
            CGAffineTransform(translationX: frame.minX, y: frame.minY).scaledBy(x: scale, y: scale))
    }
}
