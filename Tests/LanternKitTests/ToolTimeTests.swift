import Testing

@testable import LanternKit

/// The clock is read at the head of the loop and once more for the time left, and the limit may pass between the two.
/// `poll` takes a time below 0 as no limit at all, and would wait for a silent tool for good.
@Test(arguments: [0, -1, -400, -1_000, -1_001, -1_500, -2_000, -10_000])
func aTimeThatIsOverIsNoTimeForPoll(microseconds: Int) {
    #expect(Duration.microseconds(microseconds).timeForPoll == 0)
}

/// Rounded up: a part of a millisecond that is left is not none, or the loop would ask `poll` again and again.
@Test func theTimeForPollIsInWholeMillisecondsAndNeverShort() {
    #expect(Duration.microseconds(1).timeForPoll == 1)
    #expect(Duration.microseconds(1_200).timeForPoll == 2)
    #expect(Duration.seconds(2).timeForPoll == 2_000)
}

/// `system_profiler` may need far longer than the others, above all just after a login (plan 12, D3).
@Test func systemInformationHasTenSecondsAndTheOtherToolsTwo() {
    #expect(SystemTool.systemProfiler(.battery).limit == .seconds(10))
    #expect(SystemTool.systemProfiler(.drive).limit == .seconds(10))
    #expect(SystemTool.ps.limit == .seconds(2))
    #expect(SystemTool.launchctlPrint(.system).limit == .seconds(2))
    // Who asks for the health waits longer than that for it.
    #expect(Limits.profiler < Limits.patienceWithHealth)
}
