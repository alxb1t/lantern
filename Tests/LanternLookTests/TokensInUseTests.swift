import AppKit
import Testing

@testable import LanternLook

@Test(arguments: [
    (NSAppearance.Name.darkAqua, UInt32(0x2B3754)), (.aqua, 0xD0D8E5),
])
func aColourFollowsTheAppearance(name: NSAppearance.Name, value: UInt32) throws {
    let appearance = try #require(NSAppearance(named: name))
    var shown: NSColor?
    appearance.performAsCurrentDrawingAppearance {
        shown = NSColor.token(.lineHair).usingColorSpace(.sRGB)
    }

    let colour = try #require(shown)
    let parts = [colour.redComponent, colour.greenComponent, colour.blueComponent]
    #expect(
        parts.map { Int(($0 * 255).rounded()) }
            == [16, 8, 0].map { Int((value >> UInt32($0)) & 0xFF) })
}

/// macOS gives a test no appearance with more contrast: it has one only while the user has set it so.
@Test func withMoreContrastAnAppearanceHasStrongerHairlines() {
    #expect(ColourToken.lineHair.value(in: .darkAqua) == 0x2B3754)
    #expect(ColourToken.lineHair.value(in: .aqua) == 0xD0D8E5)
    #expect(ColourToken.lineHair.value(in: .accessibilityHighContrastDarkAqua) == 0x6F7D99)
    #expect(ColourToken.lineHair.value(in: .accessibilityHighContrastAqua) == 0x6F7C98)
}
