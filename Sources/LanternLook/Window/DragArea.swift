import AppKit
import SwiftUI

/// Moves the window when it is dragged, as a title bar does. It goes behind what stands on it: that still takes its clicks.
///
/// SwiftUI has a gesture for this. In a test it moved nothing below the 32 points that macOS keeps for its title bar.
struct DragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { Area() }
    func updateNSView(_ area: NSView, context: Context) {}

    private final class Area: NSView {
        /// Also while another app is in front.
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
    }
}
