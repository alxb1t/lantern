/// Whether the app follows macOS from light to dark, or holds one of the two whatever macOS is set to (plan 09).
public enum Appearance: String, CaseIterable, Sendable, Encodable {
    /// The words stand in the settings file: they never change.
    case auto, light, dark

    /// As its segment in the settings sheet reads.
    public var name: String {
        switch self {
        case .auto: "Auto"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    /// Nothing where it follows macOS.
    var isDark: Bool? {
        switch self {
        case .auto: nil
        case .light: false
        case .dark: true
        }
    }
}

/// One of the four appearances that macOS draws in.
public struct ShownAppearance: Equatable, Sendable {
    public var isDark: Bool
    /// As with *Increase contrast* on.
    public var isHighContrast: Bool

    public init(isDark: Bool, isHighContrast: Bool = false) {
        self.isDark = isDark
        self.isHighContrast = isHighContrast
    }

    public static let light = ShownAppearance(isDark: false)
    public static let dark = ShownAppearance(isDark: true)
}

/// The appearance of the app as macOS has it: that of its window, its popover, its sheets and its menus. The app gives
/// the real form, and a test a pretend one.
@MainActor
public protocol AppAppearance: AnyObject {
    /// Whether *Increase contrast* is on in macOS.
    var isHighContrast: Bool { get }
    /// The app shows this one from now on, whatever macOS is set to. Without one it follows macOS.
    func hold(_ appearance: ShownAppearance?)
    /// Tells each time that *Increase contrast* goes on or off.
    func listen(_ changed: @escaping @MainActor () -> Void)
}

/// Holds the app to what the user has chosen (plan 09), from when it is made: at each start, and at each change. It
/// sets nothing on the Mac: the choice is in Lantern's own settings.
@MainActor
public final class ChosenAppearance {
    private let app: any AppAppearance
    private let settings: SettingsStore

    public init(_ app: any AppAppearance, settings: SettingsStore) {
        self.app = app
        self.settings = settings
        hold()
        app.listen { [weak self] in self?.hold() }
    }

    public var now: Appearance { settings.now.appearance }

    /// The user chooses one, and the app shows it at once. With one that cannot be written the app shows the choice that
    /// is kept, and this throws the reason.
    public func set(_ choice: Appearance) throws {
        defer { hold() }
        try settings.change { $0.appearance = choice }
    }

    /// *Increase contrast* holds in every choice (plan 09, D6): what is held is light or dark as macOS has them then.
    private func hold() {
        app.hold(
            now.isDark.map { ShownAppearance(isDark: $0, isHighContrast: app.isHighContrast) })
    }
}
