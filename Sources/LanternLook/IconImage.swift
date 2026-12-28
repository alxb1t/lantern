import AppKit
import LanternKit

extension NSImage {
    /// The icon of the menu bar, as wide and as high as `side`. macOS gives it its colour, for a light or a dark menu bar.
    public static func lantern(
        _ icon: MenuBarIcon, side: Double = IconDrawing.side
    ) -> NSImage {
        let image = NSImage(size: NSSize(width: side, height: side), flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.scaleBy(x: side / IconDrawing.side, y: side / IconDrawing.side)
            context.setFillColor(gray: 0, alpha: 1)
            context.setStrokeColor(gray: 0, alpha: 1)
            if icon.isMarked {
                IconDrawing.mark.draw(in: context)
                context.addRect(
                    CGRect(x: 0, y: 0, width: IconDrawing.side, height: IconDrawing.side))
                context.addRect(IconDrawing.roomForMark)
                context.clip(using: .evenOdd)
            }
            for part in IconDrawing.lantern(icon.look) { part.draw(in: context) }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = icon.label
        return image
    }
}
