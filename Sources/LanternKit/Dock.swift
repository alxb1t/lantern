/// The Dock of macOS, as far as it has the icon of Lantern (plan 09, D11). An app with its icon there is also found
/// with Command-Tab, and macOS shows its menu bar. The app gives the real form, and a test a pretend one.
@MainActor
public protocol Dock: AnyObject {
    /// Puts the icon of the app into the Dock. The app starts without one.
    func showIcon()
    /// Takes it out again.
    func hideIcon()
}
