import LanternKit
import Testing

@testable import LanternLook

private func folders(_ count: Int) -> [SettingsContent.Folder] {
    (0..<count).map { SettingsContent.Folder(path: "/looms/\($0)", name: "~/\($0)") }
}

/// The sheets of the frames go from 48 to 434, and with no folder to 369.
@Test func theSheetIsAsHighAsInItsFrames() {
    #expect(SettingsLook.height(SettingsContent(folders: folders(2)), inWindow: 520) == 386)
    #expect(SettingsLook.height(SettingsContent(folders: []), inWindow: 520) == 321)
}

@Test func eachLineOfARefusalHasItsOwnRoom() {
    let both = SettingsContent(isLoginTurnedOff: true, areNoticesTurnedOff: true)

    #expect(SettingsLook.height(both, inWindow: 520) == 321 + 2 * 16)
}

@Test func withManyFoldersTheListGivesWaySoThatDoneStaysInSight() {
    let many = SettingsContent(
        isLoginTurnedOff: true, areNoticesTurnedOff: true, folders: folders(30))

    for window in [Dimension.windowMinimumHeight.points, 520, 900] {
        #expect(SettingsLook.height(many, inWindow: window) == window - SettingsLook.margin)
        #expect(SettingsLook.listRoom(many, inWindow: window) >= SettingsLook.folderRow)
    }
    #expect(SettingsLook.listRoom(many, inWindow: 2_000) == 30 * 32 + 29)
}
