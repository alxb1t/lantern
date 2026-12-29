/// What the settings sheet says: `docs/design/SPEC.md`, section 7.
public struct SettingsContent: Equatable, Sendable {
    public struct Folder: Equatable, Sendable {
        /// The full path.
        public let path: String
        /// As it is written: `~/Code`.
        public let name: String

        public init(path: String, name: String) {
            self.path = path
            self.name = name
        }
    }

    public var startsAtLogin: Bool
    /// macOS keeps Lantern out of the login items: the switch is off and disabled.
    public var isLoginTurnedOff: Bool
    public var tellsOfOverload: Bool
    public var tellsOfHealth: Bool
    /// macOS sends none of Lantern's notifications: both switches are disabled.
    public var areNoticesTurnedOff: Bool
    public var folders: [Folder]

    public static let turnedOff = "Turned off in System Settings"

    public init(
        startsAtLogin: Bool = true, isLoginTurnedOff: Bool = false, tellsOfOverload: Bool = true,
        tellsOfHealth: Bool = true, areNoticesTurnedOff: Bool = false, folders: [Folder] = []
    ) {
        self.startsAtLogin = startsAtLogin
        self.isLoginTurnedOff = isLoginTurnedOff
        self.tellsOfOverload = tellsOfOverload
        self.tellsOfHealth = tellsOfHealth
        self.areNoticesTurnedOff = areNoticesTurnedOff
        self.folders = folders
    }
}

/// What the user does in the settings sheet.
public enum SettingsStep: Equatable, Sendable {
    case startAtLogin(Bool)
    case tellOfOverload(Bool)
    case tellOfHealth(Bool)
    case addFolder
    /// By its full path.
    case removeFolder(String)
}

/// The folder chooser of macOS. The app gives the real form, and a test a pretend one.
@MainActor
public protocol FolderChooser {
    /// The full paths of the folders that the user has chosen. None when they chose none.
    func choose() async -> [String]
}
