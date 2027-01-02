/// What acts outside the app, in one value beside `Mac`, which is what the app reads (plan 16, D5): handed whole from the
/// start of the app to who needs it. `LanternOutside` makes it of the real parts, and a test of pretend ones.
///
/// No part has a default: which one it is has to be said. A start that left the Dock out would never show the icon, and
/// no test would tell.
@MainActor
public struct Outside {
    /// Finder, the clipboard and System Settings.
    public var actions: any FileActions
    public var notices: any NoticeCenter
    public var loginItems: any LoginItems
    /// The folder chooser of macOS.
    public var chooser: any FolderChooser
    /// From the start of the app on it is the one that was chosen (plan 09).
    public var appearance: any AppAppearance
    /// The icon of the app is in it while its window is open.
    public var dock: any Dock
    /// Through which VoiceOver is told what has happened.
    public var announcer: any Announcer
    public var scrollBars: any ScrollBars
    /// They are told what the app does, by which macOS treats its readings (plan 12, D10).
    public var activities: any AppActivities
    /// What the icon and the window show and what goes wrong: that is for a trial, and for who starts the app by hand.
    public var say: @MainActor (String) -> Void

    public init(
        actions: any FileActions, notices: any NoticeCenter, loginItems: any LoginItems,
        chooser: any FolderChooser, appearance: any AppAppearance, dock: any Dock,
        announcer: any Announcer, scrollBars: any ScrollBars, activities: any AppActivities,
        say: @escaping @MainActor (String) -> Void
    ) {
        self.actions = actions
        self.notices = notices
        self.loginItems = loginItems
        self.chooser = chooser
        self.appearance = appearance
        self.dock = dock
        self.announcer = announcer
        self.scrollBars = scrollBars
        self.activities = activities
        self.say = say
    }
}
