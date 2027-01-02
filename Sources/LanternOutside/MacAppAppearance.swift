import AppKit
import LanternKit

/// The appearance of the app in macOS: its window, its popover, its sheets and its menus take it. The icon in the menu
/// bar is no part of it: that one is a template, which macOS colours for the bar, and the bar may be dark over a light
/// app (plan 09, row 4).
@MainActor
public final class MacAppAppearance: AppAppearance {
    private let app: any NSAppearanceCustomization
    private var watches: [any NSObjectProtocol] = []

    public convenience init() { self.init(NSApplication.shared) }

    /// A test gives a view of its own in the place of the app.
    init(_ app: any NSAppearanceCustomization) { self.app = app }

    isolated deinit {
        for watch in watches { NSWorkspace.shared.notificationCenter.removeObserver(watch) }
    }

    public var isHighContrast: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
    }

    /// Asked for one of high contrast, macOS gives the plain one for as long as *Increase contrast* is off.
    public func hold(_ appearance: ShownAppearance?) {
        app.appearance = appearance.flatMap {
            NSAppearance(named: $0.name) ?? NSAppearance(named: $0.isDark ? .darkAqua : .aqua)
        }
    }

    public func listen(_ changed: @escaping @MainActor () -> Void) {
        watches.append(
            NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil,
                queue: .main
            ) { _ in MainActor.assumeIsolated { changed() } })
    }
}

extension ShownAppearance {
    /// As macOS names it.
    var name: NSAppearance.Name {
        switch (isDark, isHighContrast) {
        case (false, false): .aqua
        case (true, false): .darkAqua
        case (false, true): .accessibilityHighContrastAqua
        case (true, true): .accessibilityHighContrastDarkAqua
        }
    }
}
