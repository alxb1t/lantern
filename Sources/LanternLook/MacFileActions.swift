import AppKit
import LanternKit

/// The two buttons of the detail of a service: all that the app does outside itself, and neither changes a file
/// (plan 04, D2). Nothing else in the package may name Finder or the clipboard.
public struct MacFileActions: FileActions {
    public init() {}

    public func showInFinder(_ path: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: path)])
    }

    public func copyPath(_ path: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(path, forType: .string)
    }
}
