import Foundation
import LanternKit
import Testing

@testable import LanternLook

/// The file of the design for a look.
private func name(of look: IconLook) -> String {
    switch look {
    case .calm: "menubar-calm"
    case .busy: "menubar-busy"
    case .overloaded: "menubar-overloaded"
    case .noData: "menubar-no-data"
    }
}

@Test(arguments: IconLook.allCases)
func eachLookIsThatOfTheDesign(look: IconLook) throws {
    let design = try DesignDrawing(name(of: look))

    #expect(IconDrawing.lantern(look).map(inWords) == design.parts.map(inWords))
}

@Test(arguments: IconLook.allCases)
func theMarkIsThatOfTheDesign(look: IconLook) throws {
    let design = try DesignDrawing(name(of: look) + "-marked")

    #expect(
        (IconDrawing.lantern(look) + [IconDrawing.mark]).map(inWords) == design.parts.map(inWords))
    // The mask lets all of the grid through, but for the room of the dot.
    #expect(design.mask.map(inWords) == [.box(0, 0, 18, 18), room].map(inWords))
}

private var room: DrawnPart { DrawnPart(.box(IconDrawing.roomForMark, corner: 0)) }
