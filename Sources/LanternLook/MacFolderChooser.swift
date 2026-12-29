import AppKit
import LanternKit

/// The folder chooser of macOS, over the window that is in front.
public struct MacFolderChooser: FolderChooser {
    public init() {}

    public func choose() async -> [String] {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        // It would write to the disk.
        panel.canCreateDirectories = false
        panel.allowsMultipleSelection = true
        panel.prompt = "Add"
        // The app can be quit while it is there.
        panel.preventsApplicationTerminationWhenModal = false
        let answer: NSApplication.ModalResponse
        if let window = NSApplication.shared.keyWindow {
            answer = await panel.beginSheetModal(for: window)
        } else {
            answer = await panel.begin()
        }
        return answer == .OK ? panel.urls.map { $0.path(percentEncoded: false) } : []
    }
}
