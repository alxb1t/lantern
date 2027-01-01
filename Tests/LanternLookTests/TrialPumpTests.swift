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

/// Plan 13, R8-1: with the limit that every step has, a `send` that has no effect ends its test in its time, with the
/// name of the step and what there was then.
@MainActor @Test(.timeLimit(.minutes(1))) func aSendWithoutEffectEndsInItsTimeWithItsName() async {
    var tries = 0
    let began = ContinuousClock.now
    let ranOut = await #expect(throws: RanOut.self) {
        try await tryUntil(
            "Return on the loom", state: { "The loom stands" }, until: { false },
            by: { tries += 1 })
    }
    #expect(ContinuousClock.now - began >= .seconds(8))
    #expect(tries > 0)
    #expect(
        ranOut?.description
            == "Return on the loom: nothing came of it in 8.0 seconds. The loom stands")
}

/// It does its step again until the step has had its effect, and no more from then on.
@MainActor @Test(.timeLimit(.minutes(1))) func aSendIsRepeatedUntilItHasHadItsEffect() async throws
{
    var tries = 0
    try await tryUntil("a click on the loom", until: { tries == 3 }, by: { tries += 1 })
    #expect(tries == 3)
}

/// A wait for what comes by itself ends its test in the same way.
@MainActor @Test(.timeLimit(.minutes(1))) func aWaitThatRunsOutNamesWhatDidNotCome() async throws {
    var looks = 0
    try await wait(for: "the shuttle") {
        looks += 1
        return looks == 3
    }
    let ranOut = await #expect(throws: RanOut.self) {
        try await wait(for: "the shuttle", within: .milliseconds(100)) { false }
    }
    #expect(ranOut?.description == "the shuttle: nothing came of it in 0.1 seconds.")
}

@Test func aPumpThatTookTooLongIsSaidInALineWithTheTestsName() {
    #expect(
        slowPump(
            "Return in weave()", in: "theLoomWeaves()", took: .seconds(3), given: .seconds(1))
            == nil
    )
    #expect(
        slowPump(
            "Return in weave()", in: "theLoomWeaves()", took: .seconds(4), given: .seconds(1))
            == "The pump for Return in weave() in the test theLoomWeaves() took 4.0 seconds, more "
            + "than twice its 1.0 seconds and a second more")
}
