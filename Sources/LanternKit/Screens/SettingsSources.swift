/// What the settings sheet needs beside the engine and the outside: what is kept, and the two that hold to it.
@MainActor
public struct SettingsSources {
    public let store: SettingsStore
    public let login: StartAtLogin
    public let appearance: ChosenAppearance

    /// `bundle` is the path of the app that runs. From here on its appearance is the one that was chosen.
    public init(store: SettingsStore, outside: Outside, bundle: String) {
        self.store = store
        login = StartAtLogin(outside.loginItems, settings: store, bundle: bundle)
        appearance = ChosenAppearance(outside.appearance, settings: store)
    }
}
