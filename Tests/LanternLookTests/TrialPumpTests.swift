import Testing

/// The words and the arithmetic of the trials of a window, which need no window.
@Test func aPumpTookTooLongWhenItTookMoreThanTwiceItsTime() {
    #expect(!tookTooLong(.milliseconds(200), for: .milliseconds(200)))
    #expect(!tookTooLong(.milliseconds(600), for: .milliseconds(300)))
    #expect(!tookTooLong(.milliseconds(400), for: .milliseconds(200)))
    #expect(tookTooLong(.milliseconds(401), for: .milliseconds(200)))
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
            "Return in weave()", in: "theLoomWeaves()", took: .seconds(2), given: .seconds(1))
            == nil
    )
    #expect(
        slowPump(
            "Return in weave()", in: "theLoomWeaves()", took: .seconds(4), given: .seconds(1))
            == "The pump for Return in weave() in the test theLoomWeaves() took 4.0 seconds, more "
            + "than twice its 1.0 seconds")
}

/// R8-10: a pump ends early only once the work is done, it has run its smallest time and the loop has since lain a quiet
/// stretch with nothing to do. Its full time ends it in any case.
@Test(arguments: [
    // Ran, done, quiet and whether it is over, of a time of 300 ms.
    (150, true, 50, true),
    (149, true, 50, false),
    (150, false, 50, false),
    (150, true, 49, false),
    (299, false, 0, false),
    (300, false, 0, true),
    (2_000, true, 0, true),
])
func aPumpEndsEarlyOnlyAfterTheWorkAndAQuietStretch(
    ran: Int, isWorkDone: Bool, quiet: Int, isOver: Bool
) {
    #expect(
        pumpIsOver(
            ran: .milliseconds(ran), of: .milliseconds(300), isWorkDone: isWorkDone,
            quiet: .milliseconds(quiet)) == isOver)
}

/// R8-10: a slice counts as quiet only when nothing woke the loop in it. A slice that an event, a timer or a block woke
/// counts for nothing, so that what that asks for next still falls into the pump.
@Test(arguments: [
    // Timed out, wakes, woke after and whether the wait counts, of a slice of 100 ms.
    (true, 1, 100, true),
    // Something was handled: the run of the loop returned for it.
    (false, 1, 100, false),
    // A timer or a block woke the loop, and it waited again.
    (true, 2, 100, false),
    // A timer woke it before the end, and took until past the end.
    (true, 1, 99, false),
    // It never waited.
    (true, 0, 100, false),
])
func aSliceIsQuietOnlyWhenNothingWokeTheLoop(
    isTimedOut: Bool, wakes: Int, woke: Int, counts: Bool
) {
    let quiet = quietOfSlice(
        isTimedOut: isTimedOut, wakes: wakes, woke: .milliseconds(woke), of: .milliseconds(100),
        waited: .milliseconds(80))
    #expect(quiet == (counts ? .milliseconds(80) : .zero))
}
