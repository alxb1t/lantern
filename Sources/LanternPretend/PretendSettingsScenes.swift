import LanternKit

/// The states of the settings sheet that are drawn, each with the figures of its frame: the two that the design came
/// with, and one whose frame plan 09 added, with both refusals and more folders than the sheet has room for.
public enum SettingsScene: String, CaseIterable, Sendable {
    case on = "settings"
    case offAndEmpty = "settings-off-and-empty"
    case refused = "settings-refused"

    /// That of the file, without the appearance.
    public var frame: String { rawValue }

    public var content: SettingsContent {
        switch self {
        case .on:
            SettingsContent(folders: Self.folders(["Code", "Projects"]))
        case .offAndEmpty:
            SettingsContent(tellsOfOverload: false, tellsOfHealth: false)
        case .refused:
            SettingsContent(
                startsAtLogin: false, isLoginTurnedOff: true, areNoticesTurnedOff: true,
                folders: Self.folders([
                    "Code", "Projects", "Developer", "src", "Looms", "Bobbins",
                    "Documents/Acme/the looms of the second floor/shuttles", "Treadles",
                ]))
        }
    }

    private static func folders(_ names: [String]) -> [SettingsContent.Folder] {
        names.map { SettingsContent.Folder(path: "\(Mac.pretendHome)/\($0)", name: "~/\($0)") }
    }
}
