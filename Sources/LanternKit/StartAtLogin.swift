import Foundation

/// How Lantern stands in the login items of macOS.
public enum LoginState: Equatable, Sendable {
    case absent, present
    /// The user has turned it off in System Settings: only there it can be turned on again.
    case turnedOff
}

/// The login items of macOS, as far as they are Lantern's own entry. The app gives the real form, and a test a pretend one.
@MainActor
public protocol LoginItems: AnyObject {
    var state: LoginState { get }
    func register() throws
    func unregister() throws
}

/// Starts Lantern at login, the one thing that it sets on the Mac (plan 07, D1).
@MainActor
public final class StartAtLogin {
    private let items: any LoginItems
    private let settings: SettingsStore

    /// `bundle` is the path of the app that runs.
    public init(
        _ items: any LoginItems, settings: SettingsStore, bundle: String,
        home: String = NSHomeDirectory()
    ) {
        self.items = items
        self.settings = settings
    }

    /// What the switch shows.
    public var isOn: Bool { settings.now.startsAtLogin }
    /// Whether macOS keeps it off, whatever the switch says.
    public var isTurnedOff: Bool { false }

    /// Called at each start of the app.
    public func appStarted() throws {}

    /// The user presses the switch.
    public func set(_ isOn: Bool) throws {}
}
