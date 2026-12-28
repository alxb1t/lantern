import Foundation

/// The small drawing: the lantern of the sign alone, as a line drawing, never lit. `docs/design/SPEC.md`, section 15,
/// and `docs/design/icons/drawing-lantern.svg`.
enum LanternDrawing {
    static let size = CGSize(width: 26, height: 34)
    static let stroke = 1.2
    /// Where it stands in the chart of the first day: its foot is on the baseline.
    static let inChart = CGPoint(x: 204, y: 93.1)

    static let parts: [DrawnPart] = [
        line([.move(CGPoint(6.52, 7.72)), .halfCircle(CGPoint(19.48, 7.72))]),
        DrawnPart(.box(CGRect(x: 2.44, y: 7, width: 21.12, height: 4.32), corner: 1.68), ink),
        line([
            .move(CGPoint(4.84, 11.32)), .line(CGPoint(4.84, 28.6)),
            .move(CGPoint(21.16, 11.32)), .line(CGPoint(21.16, 28.6)),
        ]),
        // The flame of the sign, 2.4 times as large.
        line([
            .move(CGPoint(13, 14.68)),
            .curve(CGPoint(16, 18.4), CGPoint(16.96, 20.68), to: CGPoint(16.96, 22.84)),
            .halfCircle(CGPoint(9.04, 22.84)),
            .curve(CGPoint(9.04, 20.68), CGPoint(10, 18.4), to: CGPoint(13, 14.68)),
            .close,
        ]),
        DrawnPart(.box(CGRect(x: 1, y: 28.6, width: 24, height: 4.8), corner: 1.68), ink),
    ]

    /// The same on its ground, larger, for an empty list and for the settings
    /// (`docs/design/icons/drawing-lantern-ground.svg`).
    static let groundSize = CGSize(width: 64, height: 36)
    static let onGround: [DrawnPart] = [
        line([.move(CGPoint(20.52, 7.72)), .halfCircle(CGPoint(33.48, 7.72))]),
        DrawnPart(.box(CGRect(x: 16.44, y: 7, width: 21.12, height: 4.32), corner: 1.68), ink),
        line([
            .move(CGPoint(18.84, 11.32)), .line(CGPoint(18.84, 28.6)),
            .move(CGPoint(35.16, 11.32)), .line(CGPoint(35.16, 28.6)),
        ]),
        line([
            .move(CGPoint(27, 14.68)),
            .curve(CGPoint(30, 18.4), CGPoint(30.96, 20.68), to: CGPoint(30.96, 22.84)),
            .halfCircle(CGPoint(23.04, 22.84)),
            .curve(CGPoint(23.04, 20.68), CGPoint(24, 18.4), to: CGPoint(27, 14.68)),
            .close,
        ]),
        DrawnPart(.box(CGRect(x: 15, y: 28.6, width: 24, height: 4.8), corner: 1.68), ink),
        line([
            .move(CGPoint(1, 34.4)),
            .curve(CGPoint(17, 33.5), CGPoint(42, 34.9), to: CGPoint(63, 34)),
        ]),
    ]

    private static let ink = DrawnPart.Ink.line(width: stroke)

    private static func line(_ steps: [DrawnPart.Step]) -> DrawnPart {
        DrawnPart(.outline(steps), ink)
    }
}
