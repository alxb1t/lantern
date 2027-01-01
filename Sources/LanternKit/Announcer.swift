/// What Lantern says to VoiceOver when something has happened that the screen shows and no focused element tells
/// (plan 14, D1). The app gives the real form, and a test a pretend one.
@MainActor
public protocol Announcer: AnyObject {
    /// Says these words once. Where nobody listens, macOS drops them.
    func announce(_ words: String)
}

/// The words of each announcement (plan 14, D2).
public enum Announcement {
    public static let pathCopied = "Path copied"
    public static let scanFinished = "Scan finished"

    /// A press has left the switch of this row as it was.
    public static func notChanged(_ row: String) -> String { "\(row) was not changed" }

    /// A press has ended with System Settings keeping the switch of this row off.
    public static func turnedOff(_ row: String) -> String { "\(row): \(SettingsContent.turnedOff)" }
}
