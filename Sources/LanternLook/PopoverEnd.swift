/// How the popover came to close.
package enum PopoverEnd {
    /// The user put it away: with Escape, or with a click on the lantern.
    case putAway
    /// Another app was clicked, and has the keyboard already.
    case clickInAnotherApp
    /// Its window lost the keys, or a window of ours, the menu or the end of the app comes next.
    case other

    /// The popover made Lantern the active app. Put away without a window of ours that takes the keys, Lantern would stay that, and the keys would
    /// go nowhere: then the app that had the keyboard gets it back.
    func givesKeyboardBack(hasWindow: Bool) -> Bool { self == .putAway && !hasWindow }

    /// The same, where the app may have been hidden when the popover opened: with its icon in the Dock it is hidden as any
    /// app is, with its window open. The popover has then brought the app back, and that window with it. Such a window
    /// does not take the keys: the app is hidden again, as it was found, and that gives the keyboard back. So it is when
    /// another app is clicked: the window is not left on the screen behind that app, and to hide an app that is left
    /// takes the keyboard from nobody. Where a window of ours or the menu comes next, nothing is hidden.
    func givesKeyboardBack(hasWindow: Bool, wasHidden: Bool) -> Bool {
        self == .clickInAnotherApp
            ? wasHidden : givesKeyboardBack(hasWindow: hasWindow && !wasHidden)
    }
}
