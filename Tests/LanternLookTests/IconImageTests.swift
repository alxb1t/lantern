import AppKit
import LanternKit
import Testing

@testable import LanternLook

/// How much ink the image has at a point of its grid of 18 by 18, from the top left: 0 to 1.
private func ink(_ image: NSImage, _ x: Double, _ y: Double) throws -> Double {
    // Ten pixels a point, so that an edge is not in the way.
    let pixels = 180
    let picture = try #require(
        NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0))
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: picture)
    image.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
    return try #require(picture.colorAt(x: Int(x * 10), y: Int(y * 10))).alphaComponent
}

@Test(arguments: IconLook.allCases, [true, false])
func theIconIsATemplateOfItsSize(look: IconLook, isMarked: Bool) {
    let icon = MenuBarIcon(look: look, isMarked: isMarked)
    let image = NSImage.lantern(icon)

    #expect(image.isTemplate)
    #expect(image.size == NSSize(width: 18, height: 18))
    #expect(image.accessibilityDescription == icon.label)
}

@Test func theLightGrowsWithTheLoad() throws {
    // In the flame, in the glass beside it, and on a ray.
    let points = [(9.0, 11.6), (7, 7), (2, 10.4)]
    func lit(_ look: IconLook) throws -> [Double] {
        let image = NSImage.lantern(MenuBarIcon(look: look))
        return try points.map { try ink(image, $0.0, $0.1).rounded() }
    }

    #expect(try lit(.noData) == [0, 0, 0])
    #expect(try lit(.calm) == [1, 0, 0])
    #expect(try lit(.busy) == [1, 1, 0])
    #expect(try lit(.overloaded) == [1, 1, 1])
}

@Test func theHandleIsOnTop() throws {
    let image = NSImage.lantern(MenuBarIcon(look: .calm))

    #expect(try ink(image, 9, 0.8) == 1)
    #expect(try ink(image, 9, 2.5) == 0)
    #expect(try ink(image, 9, 17.2) == 0)
}

/// As in the frame: the last dash of a post begins where the post ends.
@Test func aPostWithoutDataEndsWithADot() throws {
    let image = NSImage.lantern(MenuBarIcon(look: .noData))

    #expect(
        try [7.0, 9, 10.5, 12.5, 13.8].map { try ink(image, 5.4, $0).rounded() } == [1, 0, 1, 0, 1])
}

@Test(arguments: IconLook.allCases)
func theMarkStandsClearOfTheLantern(look: IconLook) throws {
    let plain = NSImage.lantern(MenuBarIcon(look: look))
    let marked = NSImage.lantern(MenuBarIcon(look: look, isMarked: true))

    #expect(try ink(plain, 15.25, 2.75) == 0)
    #expect(try ink(marked, 15.25, 2.75) == 1)
    // The end of the cap makes room for it, and the foot stays.
    #expect(try ink(plain, 12.6, 4.2) == 1)
    #expect(try ink(marked, 12.6, 4.2) == 0)
    #expect(try ink(marked, 12.6, 15.2) == 1)
}
