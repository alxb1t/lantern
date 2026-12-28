import AppKit
import Testing

@testable import LanternLook

@Test(arguments: [
    (NSAppearance.Name.darkAqua, UInt32(0x2B3754)), (.aqua, 0xD0D8E5),
    (.accessibilityHighContrastDarkAqua, 0x6F7D99), (.accessibilityHighContrastAqua, 0x6F7C98),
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
