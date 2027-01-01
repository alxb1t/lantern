import AppKit
import SwiftUI

/// The window of the settings sheet, which the main window lays over itself. macOS draws its corners, its outline and
/// its shadow.
final class SettingsSheet: NSWindow {
    private let done: () -> Void

    init(_ view: some View, height: Double, done: @escaping () -> Void) {
        self.done = done
        super.init(
            contentRect: CGRect(x: 0, y: 0, width: SettingsLook.width, height: height),
            styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
        // VoiceOver names it so. It is not drawn.
        title = SettingsView.title
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        titlebarSeparatorStyle = .none
        isReleasedWhenClosed = false
        // macOS saves nothing of it for the app, and brings none back (plan 11, R2-1).
        isRestorable = false
        // The app can be quit while the sheet is there.
        preventsApplicationTerminationWhenModal = false
        for kind: NSWindow.ButtonType in [.closeButton, .miniaturizeButton, .zoomButton] {
            standardWindowButton(kind)?.isHidden = true
        }
        let content = NSHostingView(rootView: view)
        content.sizingOptions = []
        content.safeAreaRegions = []
        contentView = content
    }

    /// Makes it so high, with its top where it is.
    func fit(height: Double) {
        guard frame.height != height else { return }
        var new = frame
        new.origin.y = frame.maxY - height
        new.size.height = height
        setFrame(new, display: true)
    }

    /// Return and Escape are `Done`, and Tab goes through the stops, as in the main window. While the folder chooser is
    /// over it the keys are not its own. A key that is held down goes on with Tab alone: the Return that opened the
    /// sheet would close it, and Space would take one folder after the other.
    override func sendEvent(_ event: NSEvent) {
        guard event.type == .keyDown, attachedSheet == nil,
            event.modifierFlags.isDisjoint(with: [.command, .control, .option])
        else { return super.sendEvent(event) }
        if event.isARepeat, event.specialKey != .tab, event.specialKey != .backTab { return }
        switch event.specialKey {
        case .carriageReturn, .enter: done()
        case .tab: selectNextKeyView(nil)
        case .backTab: selectPreviousKeyView(nil)
        default:
            if event.charactersIgnoringModifiers == "\u{1B}" {
                done()
            } else {
                super.sendEvent(event)
            }
        }
    }
}
