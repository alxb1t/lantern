import Foundation
import LanternKit

/// The lantern of the menu bar, on a grid of 18 by 18 points.
public enum IconDrawing {
    /// The width and the height.
    public static let side = 18.0

    /// The dot at the top right: some view is at *warn*.
    public static let mark = DrawnPart(.disc(CGPoint(15.25, 2.75), radius: 2.25))
    /// What is cut out of the lantern to make room for the dot.
    public static let roomForMark = CGRect(x: 11.5, y: 0, width: 6.5, height: 6.5)

    public static func lantern(_ look: IconLook) -> [DrawnPart] {
        switch look {
        case .calm: frame + [posts, flame]
        case .busy: frame + [glass]
        case .overloaded: frame + [glass, rays]
        case .noData: noData
        }
    }

    private static let stroke = 1.25

    /// The handle, the cap and the foot.
    private static let frame = [
        DrawnPart(
            .outline([.move(CGPoint(6.2, 3.6)), .halfCircle(CGPoint(11.8, 3.6))]),
            .line(width: stroke)),
        .box(4, 3.5, 10, 1.75, corner: 0.6),
        .box(4, 14.25, 10, 2, corner: 0.6),
    ]

    private static let posts = DrawnPart(
        .outline([
            .move(CGPoint(5.4, 5.25)), .line(CGPoint(5.4, 14.25)),
            .move(CGPoint(12.6, 5.25)), .line(CGPoint(12.6, 14.25)),
        ]), .line(width: stroke))

    private static let flame = DrawnPart(
        .outline([
            .move(CGPoint(9, 8.6)),
            .curve(CGPoint(10.1, 9.95), CGPoint(10.5, 10.8), to: CGPoint(10.5, 11.6)),
            .halfCircle(CGPoint(7.5, 11.6)),
            .curve(CGPoint(7.5, 10.8), CGPoint(7.9, 9.95), to: CGPoint(9, 8.6)),
            .close,
        ]))

    private static let glass = DrawnPart.box(4.775, 5.25, 8.45, 9)

    private static let rays = DrawnPart(
        .outline([
            .move(CGPoint(1, 7.2)), .line(CGPoint(3.2, 8.2)),
            .move(CGPoint(0.8, 10.4)), .line(CGPoint(3.2, 10.4)),
            .move(CGPoint(1, 13.6)), .line(CGPoint(3.2, 12.6)),
            .move(CGPoint(17, 7.2)), .line(CGPoint(14.8, 8.2)),
            .move(CGPoint(17.2, 10.4)), .line(CGPoint(14.8, 10.4)),
            .move(CGPoint(17, 13.6)), .line(CGPoint(14.8, 12.6)),
        ]), .line(width: stroke))

    private static let noData =
        [
            DrawnPart(
                .outline([
                    .move(CGPoint(5.4, 6.4)), .line(CGPoint(5.4, 13.6)),
                    .move(CGPoint(12.6, 6.4)), .line(CGPoint(12.6, 13.6)),
                ]), .line(width: stroke, dash: [1.6, 2]))
        ]
        + [3.5, 14.5].flatMap { y in
            [4, 7.8, 11.6].map { x in .box(x, y, 2.4, 1.5, corner: 0.6) }
        }
}
