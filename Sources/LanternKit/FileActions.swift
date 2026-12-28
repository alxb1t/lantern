/// The only three things in the app that act outside it, and none changes a file (plan 04, D2, and plan 05). The app
/// gives the real form, and a test a pretend one.
@MainActor
public protocol FileActions {
    /// Opens a Finder window with this file selected.
    func showInFinder(_ path: String)
    /// Puts the path of the file on the clipboard.
    func copyPath(_ path: String)
    /// Opens System Settings at Privacy & Security, Files and Folders.
    func openSystemSettings()
}
