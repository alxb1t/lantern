import Foundation
import LanternKit
import LanternLook

// `Outside` of the real parts. Each part is made only here, when the start that takes it is chosen.

extension Outside {
    /// For the user's own start: what acts on the Mac is this one's alone.
    public static func usersOwn(say: @escaping @MainActor (String) -> Void) -> Outside {
        with(notices: MacNoticeCenter(say: say), loginItems: MacLoginItems(), say: say)
    }

    /// For a start that stands apart: a notice is said instead of sent, and the login items are not touched.
    public static func apart(say: @escaping @MainActor (String) -> Void) -> Outside {
        with(notices: SpokenNoticeCenter(say: say), loginItems: UntouchedLoginItems(), say: say)
    }

    /// What both starts have.
    private static func with(
        notices: any NoticeCenter, loginItems: any LoginItems,
        say: @escaping @MainActor (String) -> Void
    ) -> Outside {
        Outside(
            actions: MacFileActions(), notices: notices, loginItems: loginItems,
            chooser: MacFolderChooser(),
            // Also of a trial: the appearance is the app's own, and the choice that of its data folder.
            appearance: MacAppAppearance(),
            // The icon is there while the window is open. A trial, whose window nobody sees, never asks for it. Where
            // macOS refuses it, that is said.
            dock: MacDock(say: say),
            // Also of a trial, in which nothing is pressed.
            announcer: MacAnnouncer(),
            scrollBars: MacScrollBars(),
            // With no screen open the app asks macOS for the least that keeps its readings on time.
            activities: MacAppActivities(),
            say: say)
    }
}
