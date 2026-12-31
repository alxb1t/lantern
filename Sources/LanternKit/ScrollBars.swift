/// The kind of scroll bar that macOS has: one that lies over the content and shows while it scrolls, or one that takes
/// room beside it, as with a mouse or *Show scroll bars: Always* (plan 10, D16). The app gives the real form, and a test
/// a pretend one. It sets nothing on the Mac.
@MainActor
public protocol ScrollBars: AnyObject {
    /// The room that a bar takes when it shows: 0 for one that lies over the content.
    var room: Double { get }
    /// Tells each time that macOS is set to another kind.
    func listen(_ changed: @escaping @MainActor () -> Void)
}
