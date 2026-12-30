import LanternKit
import LanternPretend
import Testing

@testable import LanternLook

private func folders(_ count: Int) -> [SettingsContent.Folder] {
    (0..<count).map { SettingsContent.Folder(path: "/looms/\($0)", name: "~/\($0)") }
}

/// The sheets of the frames go from 48 to 473, and with no folder to 408: 39 further than before the row `Appearance`
/// (plan 09), which is its 38 and the hairline above it.
@Test func theSheetIsAsHighAsInItsFrames() {
    #expect(SettingsLook.height(SettingsContent(folders: folders(2)), inWindow: 520) == 425)
    #expect(SettingsLook.height(SettingsContent(folders: []), inWindow: 520) == 360)
}

/// The line under `Start at login` has 6 more below it, before the hairline over `Appearance`: without them its words
/// stand on the hairline. The one under the notifications has the room over the next heading.
@Test func eachLineOfARefusalHasItsOwnRoom() {
    let login = SettingsContent(isLoginTurnedOff: true)
    let notices = SettingsContent(areNoticesTurnedOff: true)
    let both = SettingsContent(isLoginTurnedOff: true, areNoticesTurnedOff: true)

    #expect(SettingsLook.height(login, inWindow: 520) == 360 + 16 + 6)
    #expect(SettingsLook.height(notices, inWindow: 520) == 360 + 16)
    #expect(SettingsLook.height(both, inWindow: 520) == 360 + 16 + 6 + 16)
}

/// The frame `settings-refused`: under a window of 520 the sheet goes from 48 to 528, and of its eight folders the list
/// has room for 82 points, which is two rows and half of the third.
@Test func withBothRefusalsAndEightFoldersTheSheetIsAsInItsFrame() {
    let refused = SettingsScene.refused.content

    #expect(refused.folders.count == 8)
    #expect(SettingsLook.height(refused, inWindow: 520) == 480)
    #expect(SettingsLook.listRoom(refused, inWindow: 520) == 82)
}

@Test func withManyFoldersTheListGivesWaySoThatDoneStaysInSight() {
    let many = SettingsContent(
        isLoginTurnedOff: true, areNoticesTurnedOff: true, folders: folders(30))

    for window in [520.0, 900] {
        #expect(SettingsLook.height(many, inWindow: window) == window - SettingsLook.margin)
        #expect(SettingsLook.listRoom(many, inWindow: window) >= SettingsLook.folderRow)
    }
    #expect(SettingsLook.listRoom(many, inWindow: 2_000) == 30 * 32 + 29)
}

/// With the row `Appearance` (plan 09) and both refusals, the smallest window has no 40 left over: the list keeps one
/// row, and the sheet ends 10 above the lower edge of the window. Without a refusal it leaves the 40.
@Test func inTheSmallestWindowTheListKeepsOneRowAndTheSheetStaysInsideTheWindow() {
    let smallest = Dimension.windowMinimumHeight.points
    let refused = SettingsContent(
        isLoginTurnedOff: true, areNoticesTurnedOff: true, folders: folders(30))

    #expect(smallest == 440)
    #expect(SettingsLook.listRoom(refused, inWindow: smallest) == SettingsLook.folderRow)
    #expect(SettingsLook.height(refused, inWindow: smallest) == 430)
    #expect(
        SettingsLook.height(SettingsContent(folders: folders(30)), inWindow: smallest)
            == smallest - SettingsLook.margin)
}
