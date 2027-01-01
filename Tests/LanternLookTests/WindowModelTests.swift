import LanternKit
import LanternPretend
import Testing

@testable import LanternLook

@MainActor
@Test func theArrowsGoFromViewToView() {
    var chosen: [Topic] = []
    let model = WindowModel(
        WindowContent(PopoverScene.normal.overview), view: .hogs,
        steps: WindowSteps(viewChanged: { chosen.append($0) }))

    for _ in 0..<3 { model.move(.down) }
    #expect(model.view == .health)
    for _ in 0..<5 { model.move(.up) }
    #expect(model.view == .load)

    // At the last one nothing changes.
    #expect(chosen == [.disk, .health, .disk, .hogs, .load])
}

@Test func anItemOfTheSidebarHasTheColoursOfTheDesign() {
    func look(_ isSelected: Bool, _ isHovered: Bool, _ isPressed: Bool) -> [ColourToken?] {
        let look = SidebarItemLook(
            .view(.disk), isSelected: isSelected, isHovered: isHovered, isPressed: isPressed)
        #expect(look.isBold == isSelected)
        return [look.fill, look.text, look.symbol]
    }
    #expect(look(false, false, false) == [nil, .textPrimary, .textSecondary])
    #expect(look(false, true, false) == [.fillHover, .textPrimary, .textSecondary])
    #expect(look(false, true, true) == [.fillPressed, .textPrimary, .textSecondary])
    // The pointer changes nothing on the one that is chosen.
    #expect(look(true, false, false) == [.fillSelected, .accent, .accent])
    #expect(look(true, true, true) == [.fillSelected, .accent, .accent])

    #expect(SidebarItemLook(.settings).text == .textSecondary)
}
