import AppKit
import LanternKit

/// The buttons of the detail of a service and of a place in Disk: all that the app does outside itself, and none
/// changes a file (plan 04, D2, and plan 05). Nothing else in the package may name Finder, the clipboard or System
/// Settings.
public struct MacFileActions: FileActions {
    public init() {}

    public func showInFinder(_ path: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: path)])
    }

    public func copyPath(_ path: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(path, forType: .string)
    }

    public func openSystemSettings() {
        // The address of SPEC 5.3.
        let address =
            "x-apple.systempreferences:com.apple.preference.security?Privacy_FilesAndFolders"
        if let url = URL(string: address) { NSWorkspace.shared.open(url) }
    }
}
