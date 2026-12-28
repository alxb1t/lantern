import Testing

@testable import LanternLook

@Test func theKeyboardGoesBackWhenThePopoverIsPutAwayAndNothingOfOursIsOpen() {
    #expect(PopoverEnd.putAway.givesKeyboardBack(hasWindow: false))
    // The window of the app has it then.
    #expect(!PopoverEnd.putAway.givesKeyboardBack(hasWindow: true))
    // Another app was clicked and has it already, or a window, the menu or the end of the app comes next.
    #expect(!PopoverEnd.other.givesKeyboardBack(hasWindow: false))
    #expect(!PopoverEnd.other.givesKeyboardBack(hasWindow: true))
}
