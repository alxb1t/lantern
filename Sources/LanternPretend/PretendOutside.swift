import LanternKit

/// Notifications that nobody sees. The user of the pretend Mac answers as the test says.
@MainActor
public final class PretendNoticeCenter: NoticeCenter {
    public var allows: NoticePermission
    /// What the user answers when they are asked.
    public var answer = true
    public private(set) var sent: [Notice] = []
    /// How often the user was asked.
    public private(set) var asked = 0
    private var open: @MainActor (NoticeTarget) -> Void = { _ in }

    public init(_ allows: NoticePermission = .allowed) { self.allows = allows }

    public func permission() async -> NoticePermission { allows }
    public func ask() async -> Bool {
        asked += 1
        allows = answer ? .allowed : .refused
        return answer
    }
    public func send(_ notice: Notice) async -> Bool {
        guard allows == .allowed else { return false }
        sent.append(notice)
        return true
    }
    public func listen(_ open: @escaping @MainActor (NoticeTarget) -> Void) { self.open = open }

    /// The user clicks on it.
    public func click(_ notice: Notice) { open(notice.target) }
}

/// Login items that no Mac has.
@MainActor
public final class PretendLoginItems: LoginItems {
    public struct Refused: Error {}

    public var state: LoginState
    /// Whether they take nothing: what is asked for then throws `Refused`.
    public var refuses = false
    /// Whether what is registered then waits for the user in System Settings: it is turned off until they allow it.
    public var needsApproval = false
    /// What was asked for, in order.
    public private(set) var asked: [String] = []

    public init(_ state: LoginState = .absent) { self.state = state }

    public func register() throws {
        asked.append("register")
        if needsApproval { state = .turnedOff }
        if refuses { throw Refused() }
        if !needsApproval { state = .present }
    }
    public func unregister() throws {
        asked.append("unregister")
        if refuses { throw Refused() }
        state = .absent
    }
}

/// A folder chooser that nobody sees: the user has made their choice before.
@MainActor
public final class PretendFolderChooser: FolderChooser {
    public var choice: [String]
    /// How often it was opened.
    public private(set) var opened = 0

    public init(_ choice: [String] = []) { self.choice = choice }

    public func choose() async -> [String] {
        opened += 1
        return choice
    }
}

/// The appearance of an app that no screen shows, under a macOS that the test sets.
@MainActor
public final class PretendAppAppearance: AppAppearance {
    /// What macOS is set to. It tells when *Increase contrast* goes on or off, as macOS does.
    public var system: ShownAppearance {
        didSet {
            guard system.isHighContrast != oldValue.isHighContrast else { return }
            for tell in listeners { tell() }
        }
    }
    /// What the app was given last.
    public private(set) var held: ShownAppearance?
    private var listeners: [@MainActor () -> Void] = []

    public init(_ system: ShownAppearance = .light) { self.system = system }

    /// What a window of the app is seen in.
    public var shown: ShownAppearance { held ?? system }

    public var isHighContrast: Bool { system.isHighContrast }
    public func hold(_ appearance: ShownAppearance?) { held = appearance }
    public func listen(_ changed: @escaping @MainActor () -> Void) { listeners.append(changed) }
}

/// The scroll bars of a Mac that the test sets: they take so much room, or lie over the content.
@MainActor
public final class PretendScrollBars: ScrollBars {
    public var room: Double {
        didSet {
            guard room != oldValue else { return }
            for tell in listeners { tell() }
        }
    }
    private var listeners: [@MainActor () -> Void] = []

    public init(_ room: Double = 0) { self.room = room }

    public func listen(_ changed: @escaping @MainActor () -> Void) { listeners.append(changed) }
}

/// Keeps what was to be said to VoiceOver. Nobody hears it.
@MainActor
public final class PretendAnnouncer: Announcer {
    public private(set) var said: [String] = []

    public init() {}

    public func announce(_ words: String) { said.append(words) }
}

/// A Dock that no screen shows.
@MainActor
public final class PretendDock: Dock {
    /// Whether the icon of the app is in it.
    public private(set) var hasIcon = false
    /// What was asked for, in order.
    public private(set) var asked: [String] = []

    public init() {}

    public func showIcon() {
        asked.append("show")
        hasIcon = true
    }
    public func hideIcon() {
        asked.append("hide")
        hasIcon = false
    }
}
