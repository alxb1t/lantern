import CoreGraphics
import Foundation

extension DrawnPart {
    /// Draws it in the colours that the context has. The context counts from the top.
    func draw(in context: CGContext) {
        context.addPath(path)
        switch ink {
        case .filled:
            context.fillPath()
        case .line(let width, let dash):
            context.setLineWidth(width)
            context.setLineCap(.round)
            context.setLineDash(phase: 0, lengths: dash.map { CGFloat($0) })
            context.strokePath()
        }
    }

    var path: CGPath {
        let path = CGMutablePath()
        switch shape {
        case .box(let box, let corner):
            path.addRoundedRect(in: box, cornerWidth: corner, cornerHeight: corner)
        case .disc(let centre, let radius):
            path.addEllipse(
                in: CGRect(
                    x: centre.x - radius, y: centre.y - radius, width: 2 * radius,
                    height: 2 * radius))
        case .outline(let steps):
            for step in steps { path.add(step) }
        }
        return path
    }
}

extension CGMutablePath {
    fileprivate func add(_ step: DrawnPart.Step) {
        switch step {
        case .move(let point): move(to: point)
        case .line(let point): addLine(to: point)
        case .halfCircle(let end):
            let start = currentPoint
            let centre = CGPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2)
            let angle = atan2(start.y - centre.y, start.x - centre.x)
            // Clockwise on a screen is towards a larger angle, for y grows downwards there. Core Graphics calls the
            // same way counterclockwise.
            addArc(
                center: centre, radius: hypot(end.x - start.x, end.y - start.y) / 2,
                startAngle: angle, endAngle: angle + .pi, clockwise: false)
        case .curve(let first, let second, let end):
            addCurve(to: end, control1: first, control2: second)
        case .close: closeSubpath()
        }
    }
}
