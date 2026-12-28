import AppKit
import LanternKit

/// Takes the keys of the popover, and holds what is seen. macOS gives its own buttons the keyboard only when the user has
/// set it so; here the arrows and Tab always work.
final class KeyView: NSView {
    private let take: (PopoverKey) -> Void

    init(_ content: NSView, take: @escaping (PopoverKey) -> Void) {
        self.take = take
        super.init(frame: content.frame)
        content.autoresizingMask = [.width, .height]
        addSubview(content)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        guard let key = PopoverKey(event) else { return super.keyDown(with: event) }
        take(key)
    }

    /// A key with Command comes here first. Without a menu bar of its own the app has nobody else to take Command-Q.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard PopoverKey(event) == .quit else { return super.performKeyEquivalent(with: event) }
        take(.quit)
        return true
    }
}

extension PopoverKey {
    /// Nothing for a key that the popover does not take.
    init?(_ event: NSEvent) {
        let held = event.modifierFlags.intersection([.command, .control, .option])
        if held == .command, event.charactersIgnoringModifiers?.lowercased() == "q" {
            self = .quit
            return
        }
        guard held.isEmpty else { return nil }
        switch event.specialKey {
        case .upArrow: self = .up
        case .downArrow: self = .down
        case .tab: self = .next
        case .backTab: self = .back
        case .carriageReturn, .enter: self = .press
        default:
            switch event.charactersIgnoringModifiers {
            case " ": self = .press
            case "\u{1B}": self = .close
            default: return nil
            }
        }
    }
}
