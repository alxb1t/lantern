import Foundation
import LanternKit
import Testing

@testable import LanternLook

/// The file of the design for a look.
private func name(of look: SignLook) -> String {
    switch look {
    case .lit: "lantern-sign-lit"
    case .dim: "lantern-sign-dim"
    case .out: "lantern-sign-out"
    }
}

/// The parts of a look with their colours, in words and in no order: none of them covers another but the posts, which
/// stand on the glass.
private func drawing(_ look: SignLook, hasGlow: Bool, isDark: Bool) -> Set<String> {
    let light = SignLight(look)
    let glow = [(SignDrawing.outerGlow, light.outerGlow), (SignDrawing.innerGlow, light.innerGlow)]
    let parts: [(DrawnPart, ColourToken?)] =
        (hasGlow ? glow : []) + [
            (SignDrawing.glass, light.glass), (SignDrawing.flame, light.flame),
        ]
        + SignDrawing.iron.map { ($0, .lanternIron) }
    return Set(
        parts.compactMap { part, colour in
            colour.map { "\(written(isDark ? $0.dark : $0.light)) \(inWords(part))" }
        })
}

private func drawing(_ design: DesignDrawing) -> Set<String> {
    Set(zip(design.colours, design.parts).map { "\($0) \(inWords($1))" })
}

@Test(arguments: SignLook.allCases, [true, false])
func theSignIsThatOfTheDesign(look: SignLook, isDark: Bool) throws {
    let design = try DesignDrawing("\(name(of: look)).\(isDark ? "dark" : "light")")
    #expect(drawing(look, hasGlow: false, isDark: isDark) == drawing(design))
}

/// In the popover it glows.
@Test(
    arguments: [("normal", SignLook.lit), ("on-battery", .dim), ("no-data", .out)], [true, false])
func theGlowIsThatOfTheFrame(frame: (name: String, look: SignLook), isDark: Bool) throws {
    let sign = try popoverDrawing(frame.look.label, in: frame.name, isDark: isDark)
    #expect(drawing(frame.look, hasGlow: true, isDark: isDark) == drawing(sign))
}

/// `docs/design/tokens.json`, as far as it speaks of the sign.
private struct SignInTokens: Decodable {
    struct Sign: Decodable {
        struct Look: Decodable {
            let glass: String?
            let flame: String?
            let label: String
        }
        struct Glow: Decodable {
            let outerRadius: Double
            let innerRadius: Double
            let centreOn18Grid: [Double]
        }
        let sizes: [String: Double]
        let looks: [String: Look]
        let glow: Glow
        let motionSeconds: Double
    }
    let lanternSign: Sign
}

@Test func theSignIsThatOfTheTokens() throws {
    let sign = try JSONDecoder().decode(
        SignInTokens.self,
        from: Data(contentsOf: packageFolder.appending(path: "docs/design/tokens.json"))
    ).lanternSign

    #expect(sign.sizes == ["popover": SignDrawing.side, "window": SignDrawing.sideInWindow])
    #expect(sign.motionSeconds == SignDrawing.changeSeconds)
    #expect(sign.looks.count == SignLook.allCases.count)
    for look in SignLook.allCases {
        let design = try #require(sign.looks["\(look)"])
        #expect(design.glass == SignLight(look).glass?.rawValue)
        #expect(design.flame == SignLight(look).flame?.rawValue)
        #expect(design.label == look.label)
    }
    let centre = CGPoint(sign.glow.centreOn18Grid[0], sign.glow.centreOn18Grid[1])
    #expect(SignDrawing.outerGlow.shape == .disc(centre, radius: sign.glow.outerRadius))
    #expect(SignDrawing.innerGlow.shape == .disc(centre, radius: sign.glow.innerRadius))
}
