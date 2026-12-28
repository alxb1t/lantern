import LanternKit

/// Keeps what was asked of it. Nothing leaves the test.
@MainActor
public final class PretendFileActions: FileActions {
    /// The paths that were shown in the pretend Finder.
    public private(set) var shown: [String] = []
    /// What is on the pretend clipboard.
    public private(set) var clipboard: String?
    /// How often the pretend System Settings were opened.
    public private(set) var settingsOpened = 0

    public init() {}

    public func showInFinder(_ path: String) { shown.append(path) }
    public func copyPath(_ path: String) { clipboard = path }
    public func openSystemSettings() { settingsOpened += 1 }
}
