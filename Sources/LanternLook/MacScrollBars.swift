import AppKit
import LanternKit

/// The scroll bars as macOS has them: with a mouse, or *Show scroll bars: Always* in System Settings, one takes room
/// beside the content. It only reads them.
@MainActor
public final class MacScrollBars: ScrollBars {
    private var watches: [any NSObjectProtocol] = []

    public init() {}

    isolated deinit {
        for watch in watches { NotificationCenter.default.removeObserver(watch) }
    }

    public var room: Double {
        NSScroller.preferredScrollerStyle == .legacy
            ? NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy) : 0
    }

    public func listen(_ changed: @escaping @MainActor () -> Void) {
        watches.append(
            NotificationCenter.default.addObserver(
                forName: NSScroller.preferredScrollerStyleDidChangeNotification, object: nil,
                queue: .main
            ) { _ in MainActor.assumeIsolated { changed() } })
    }
}
