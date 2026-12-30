import AppKit
import LanternKit

/// The Dock of macOS. An icon is there for an app of the regular kind, and `Info.plist` starts Lantern as one of the
/// other kind, with `LSUIElement`: so the app changes its kind while it runs (plan 09, D11). The Dock draws the icon of
/// the bundle, and its menu and the menu bar are those that macOS gives an app with an icon.
@MainActor
public final class MacDock: Dock {
    private let say: @MainActor (String) -> Void
    private let change: @MainActor (NSApplication.ActivationPolicy) -> Bool

    /// It says where macOS refuses: no icon comes then, or none goes. `change` asks macOS for the kind and answers whether
    /// that was done; a test gives another.
    public init(
        say: @escaping @MainActor (String) -> Void,
        change: @escaping @MainActor (NSApplication.ActivationPolicy) -> Bool = {
            NSApplication.shared.setActivationPolicy($0)
        }
    ) {
        self.say = say
        self.change = change
    }

    public func showIcon() {
        if !change(.regular) { say("macOS has not put the icon of the app into the Dock") }
    }

    /// Back to the kind that the app starts with.
    public func hideIcon() {
        if !change(.accessory) { say("macOS has not taken the icon of the app out of the Dock") }
    }
}
