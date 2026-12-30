import AppKit
import LanternKit

/// The Dock of macOS. An icon is there for an app of the regular kind, and `Info.plist` starts Lantern as one of the
/// other kind, with `LSUIElement`: so the app changes its kind while it runs (plan 09, D11). The Dock draws the icon of
/// the bundle, and its menu and the menu bar are those that macOS gives an app with an icon.
@MainActor
public final class MacDock: Dock {
    public init() {}

    public func showIcon() { NSApplication.shared.setActivationPolicy(.regular) }
    /// Back to the kind that the app starts with.
    public func hideIcon() { NSApplication.shared.setActivationPolicy(.accessory) }
}
