import Testing

/// The words and the arithmetic of the trials of a window, which need no window.
@Test func aPumpTookTooLongWhenItTookMoreThanTwiceItsTimeAndASecondMore() {
    #expect(!tookTooLong(.milliseconds(200), for: .milliseconds(200)))
    // Twice its time is nothing for a short pump on a busy Mac.
    #expect(!tookTooLong(.milliseconds(600), for: .milliseconds(300)))
    #expect(!tookTooLong(.milliseconds(1_400), for: .milliseconds(200)))
    #expect(tookTooLong(.milliseconds(1_401), for: .milliseconds(200)))
}

@Test func aKeyIsCalledByItsName() {
    #expect(keyName(36) == "Return")
    #expect(keyName(49) == "Space")
    #expect(keyName(48) == "Tab")
    #expect(keyName(48, shift: true) == "Shift-Tab")
    #expect(keyName(125) == "Down")
    #expect(keyName(12) == "key 12")
}
