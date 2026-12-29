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

/// Starts Lantern at login, the one thing that it sets on the Mac (plan 07, D1). It touches the login items only when
/// the app runs from an Applications folder: a copy in a build folder never does.
@MainActor
public final class StartAtLogin {
    private let items: any LoginItems
    private let settings: SettingsStore
    private let isInApplications: Bool

    /// `bundle` is the path of the app that runs.
    public init(
        _ items: any LoginItems, settings: SettingsStore, bundle: String,
        home: String = NSHomeDirectory()
    ) {
        self.items = items
        self.settings = settings
        isInApplications = Self.isInApplications(bundle, home: home)
    }

    /// What the switch shows.
    public var isOn: Bool { settings.now.startsAtLogin }
    /// Whether macOS keeps it off, whatever the switch says.
    public var isTurnedOff: Bool { items.state == .turnedOff }

    /// Called at each start of the app.
    public func appStarted() throws {
        if isOn { try add() }
    }

    /// The user presses the switch. It acts on the login items at once. When the setting cannot be written it holds all
    /// the same, the login items are set, and then this throws the reason.
    public func set(_ isOn: Bool) throws {
        let written = Result { try settings.change { $0.startsAtLogin = isOn } }
        try isOn ? add() : takeOut()
        try written.get()
    }

    /// One that is there stays as it is, also when the user has turned it off.
    private func add() throws {
        guard isInApplications, items.state == .absent else { return }
        try items.register()
    }

    private func takeOut() throws {
        guard isInApplications, items.state != .absent else { return }
        try items.unregister()
    }

    /// Whether the app lies in `/Applications` or `~/Applications`, or in a folder in one of them.
    private static func isInApplications(_ bundle: String, home: String) -> Bool {
        let bundle = names(bundle)
        return [["Applications"], names(home) + ["Applications"]].contains {
            bundle.count > $0.count && bundle.starts(with: $0)
        }
    }

    /// The folders of a path, one after the other, with each `..` taken back.
    private static func names(_ path: String) -> [Substring] {
        path.split(separator: "/").reduce(into: []) { names, name in
            if name == ".." { _ = names.popLast() } else if name != "." { names.append(name) }
        }
    }
}
