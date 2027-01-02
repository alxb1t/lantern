/// The folder chooser of macOS. The app gives the real form, and a test a pretend one.
@MainActor
public protocol FolderChooser {
    /// The full paths of the folders that the user has chosen. None when they chose none.
    func choose() async -> [String]
}
