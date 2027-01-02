import Foundation
import LanternKit

/// The lantern sign, on a grid of 18 by 18 points: `docs/design/SPEC.md`, sections 10 and 13.
enum SignDrawing {
    /// The width and the height of the grid. In the popover the sign has this size.
    static let side = 18.0
    /// Its size in the header of the window.
    static let sideInWindow = 16.0
    /// How long its light takes to change.
    static let changeSeconds = MotionToken.lanternLight.seconds

    /// The handle, the posts, the cap and the foot. They never change.
    static let iron = [
        DrawnPart(
            .outline([.move(CGPoint(6.3, 4.4)), .halfCircle(CGPoint(11.7, 4.4))]),
            .line(width: 1.2, hasRoundEnds: false)),
        DrawnPart(
            .outline([
                .move(CGPoint(5.6, 5.6)), .line(CGPoint(5.6, 13.4)),
                .move(CGPoint(12.4, 5.6)), .line(CGPoint(12.4, 13.4)),
            ]), .line(width: 1.1, hasRoundEnds: false)),
        .box(4.6, 4.1, 8.8, 1.8, corner: 0.7),
        .box(4, 13.1, 10, 2, corner: 0.7),
    ]

    static let glass = DrawnPart.box(5.6, 5.6, 6.8, 7.8)

    static let flame = DrawnPart(
        .outline([
            .move(CGPoint(9, 7.3)),
            .curve(CGPoint(10.25, 8.85), CGPoint(10.65, 9.8), to: CGPoint(10.65, 10.7)),
            .halfCircle(CGPoint(7.35, 10.7)),
            .curve(CGPoint(7.35, 9.8), CGPoint(7.75, 8.85), to: CGPoint(9, 7.3)),
            .close,
        ]))

    // The two flat discs behind it, in the popover only. They are larger than the grid.
    static let outerGlow = DrawnPart(.disc(CGPoint(9, 9.5), radius: 19))
    static let innerGlow = DrawnPart(.disc(CGPoint(9, 9.5), radius: 12.5))
}

/// The light of a look: a part of it without a colour is not there.
struct SignLight: Equatable {
    var glass: ColourToken?
    var flame: ColourToken?
    var outerGlow: ColourToken?
    var innerGlow: ColourToken?

    init(_ look: SignLook) {
        switch look {
        case .lit:
            (glass, flame) = (.lanternGlass, .lanternFlame)
            (outerGlow, innerGlow) = (.glowOuter, .glowInner)
        case .dim: (glass, innerGlow) = (.lanternGlassDim, .glowOuter)
        case .out: break
        }
    }
}
