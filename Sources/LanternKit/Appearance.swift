/// Whether the app follows macOS from light to dark, or holds one of the two whatever macOS is set to (plan 09).
public enum Appearance: String, CaseIterable, Sendable {
    /// The words stand in the settings file: they never change.
    case auto, light, dark
}
