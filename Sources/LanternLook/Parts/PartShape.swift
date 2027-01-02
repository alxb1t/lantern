import SwiftUI

/// One part of a drawing, to be filled with its colour: a line is a shape as wide as it is drawn.
struct PartShape: Shape {
    let part: DrawnPart
    /// How large the drawing is, against its grid.
    var scale = 1.0
    /// How a line of it turns a corner.
    var lineJoin = CGLineJoin.miter

    nonisolated func path(in frame: CGRect) -> Path {
        part.filledPath(lineJoin: lineJoin).applying(
            CGAffineTransform(translationX: frame.minX, y: frame.minY).scaledBy(x: scale, y: scale))
    }
}

/// Several parts of one colour as one shape, to be filled at once. They are to share no pixel (`Fill`).
struct FillShape: Shape {
    let parts: [DrawnPart]

    nonisolated func path(in frame: CGRect) -> Path {
        var all = Path()
        for part in parts {
            all.addPath(
                part.filledPath(lineJoin: .miter),
                transform: CGAffineTransform(translationX: frame.minX, y: frame.minY))
        }
        return all
    }
}

extension DrawnPart {
    /// What is filled for it, on its grid.
    fileprivate func filledPath(lineJoin: CGLineJoin) -> Path {
        let outline = Path(path)
        switch ink {
        case .filled: return outline
        case .line(let width, let dash, let hasRoundEnds):
            return outline.strokedPath(
                StrokeStyle(
                    lineWidth: width, lineCap: hasRoundEnds ? .round : .butt,
                    lineJoin: lineJoin, dash: dash.map { CGFloat($0) }))
        }
    }
}
