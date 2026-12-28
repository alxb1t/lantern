/// How the popover came to close.
enum PopoverEnd {
    /// The user put it away: with Escape, or with a click on the lantern.
    case putAway
    /// Another app or window was clicked, or a window of ours, the menu or the end of the app comes next.
    case other

    /// The popover made Lantern the active app. Put away without a window of ours that takes the keys, Lantern would stay that, and the keys would
    /// go nowhere: then the app that had the keyboard gets it back.
    func givesKeyboardBack(hasWindow: Bool) -> Bool { self == .putAway && !hasWindow }
}
