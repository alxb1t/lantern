import AppKit
import LanternKit

/// The announcements of macOS, which VoiceOver says (plan 14, D1). One is posted whether or not VoiceOver is on: macOS
/// drops it when nobody listens.
@MainActor
public final class MacAnnouncer: Announcer {
    public init() {}

    /// On the window of the app that has the keyboard, or else on the app. Of high priority, so that the new words of a
    /// button that was pressed do not swallow it.
    public func announce(_ words: String) {
        let app = NSApplication.shared
        let element: NSResponder = app.keyWindow ?? app
        NSAccessibility.post(
            element: element, notification: .announcementRequested,
            userInfo: [
                .announcement: words,
                .priority: NSAccessibilityPriorityLevel.high.rawValue,
            ])
    }
}
