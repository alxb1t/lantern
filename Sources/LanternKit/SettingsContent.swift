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
    /// What is chosen of `Auto`, `Light` and `Dark`.
    public var appearance: Appearance
    public var tellsOfOverload: Bool
    public var tellsOfHealth: Bool
    /// macOS sends none of Lantern's notifications: both switches are disabled.
    public var areNoticesTurnedOff: Bool
    public var folders: [Folder]
    /// The settings that could not be saved, until a change is kept (plan 12, D15). Each is as the file holds it.
    public var unsaved: Set<Row>

    /// A setting, by the row under which a line about it stands: that of the folders is `Add folder`.
    public enum Row: CaseIterable, Sendable {
        case startAtLogin, appearance, overload, health, folders
    }

    /// The words of the rows with a switch, which an announcement says too (plan 14, D2).
    public static let startAtLoginTitle = "Start at login"
    public static let overloadTitle = "Sustained overload"
    public static let healthTitle = "Health warning"
    /// Of the row of the appearance: the word of System Settings.
    public static let appearanceTitle = "Appearance"
    /// The heading over the two kinds of notifications.
    public static let notificationsTitle = "Notifications"
    public static let turnedOff = "Turned off in System Settings"
    public static let notSaved = "Could not be saved."

    /// The lines that stand under a row, from the top down.
    public func notes(under row: Row) -> [String] {
        let isTurnedOff =
            switch row {
            case .startAtLogin: isLoginTurnedOff
            // One line for both switches of the notifications, below the second.
            case .health: areNoticesTurnedOff
            case .appearance, .overload, .folders: false
            }
        return (unsaved.contains(row) ? [Self.notSaved] : [])
            + (isTurnedOff ? [Self.turnedOff] : [])
    }

    /// A row with a switch as it stands: its words, what it shows, and whether System Settings has it off. Nothing for
    /// a row without one.
    func switched(_ row: Row) -> (title: String, isOn: Bool, isTurnedOff: Bool)? {
        switch row {
        case .startAtLogin: (Self.startAtLoginTitle, startsAtLogin, isLoginTurnedOff)
        case .overload: (Self.overloadTitle, tellsOfOverload, areNoticesTurnedOff)
        case .health: (Self.healthTitle, tellsOfHealth, areNoticesTurnedOff)
        case .appearance, .folders: nil
        }
    }

    public init(
        startsAtLogin: Bool = true, isLoginTurnedOff: Bool = false,
        appearance: Appearance = .auto, tellsOfOverload: Bool = true, tellsOfHealth: Bool = true,
        areNoticesTurnedOff: Bool = false, folders: [Folder] = [], unsaved: Set<Row> = []
    ) {
        self.startsAtLogin = startsAtLogin
        self.isLoginTurnedOff = isLoginTurnedOff
        self.appearance = appearance
        self.tellsOfOverload = tellsOfOverload
        self.tellsOfHealth = tellsOfHealth
        self.areNoticesTurnedOff = areNoticesTurnedOff
        self.folders = folders
        self.unsaved = unsaved
    }
}

/// What the user does in the settings sheet.
public enum SettingsStep: Equatable, Sendable {
    case startAtLogin(Bool)
    case appearance(Appearance)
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
