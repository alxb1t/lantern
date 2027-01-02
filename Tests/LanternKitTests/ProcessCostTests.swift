import Foundation
import Testing

@testable import LanternKit
@testable import LanternTools

/// A clock that counts 24 million ticks a second, as that of a Mac with an Apple chip.
private let ticks = Timebase(numer: 125, denom: 3)

@Test func theTicksOfTheMachClockAreNoNanoseconds() {
    #expect(ticks.duration(of: 24_000_000) == .seconds(1))
    #expect(Timebase(numer: 1, denom: 1).duration(of: 1_500_000_000) == .milliseconds(1_500))
    // Months of CPU time: the product of ticks and numerator stays in range.
    #expect(ticks.duration(of: 24_000_000 * 10_000_000) == .seconds(10_000_000))
}

private func report(
    after age: Duration = .seconds(1_200), own: Duration = .seconds(3),
    children: Duration = .seconds(1), memory: Int = 30 * 1_024 * 1_024,
    mostMemory: Int = 40 * 1_024 * 1_024, hasWindow: Bool = false
) -> AppCostReport {
    AppCostReport(
        ProcessUsage(
            age: age,
            cost: Cost(
                own: own, tools: children, memoryBytes: memory, mostMemoryBytes: mostMemory)),
        hasWindow: hasWindow)
}

@Test func theAppAndItsToolsCountOverTheTimeSinceItsStart() {
    let report = report()

    #expect(report.isUnderTheLimits)
    #expect(
        report.text == """
            The app ran for 20 min from its start, without a window, with a record of its own.
            CPU       0.33% of one core: 0.25% its own, 0.08% of the tools it started; the limit is 1.00%
            memory    40 MB at its highest, 30 MB at the end; the limit is 60 MB
            measured  all since the process began, the start of the app too, which costs the most: a shorter \
            run is dearer by the minute. No scan of the disk is in it: the first waits for a click.
            Under both limits.
            """)
}

@Test(arguments: [
    (Duration.seconds(13), 0, "Over the limit of the CPU."),
    (.seconds(3), 61, "Over the limit of the memory."),
    (.seconds(13), 61, "Over the limit of the CPU and of the memory."),
])
func aboveALimitItIsRed(own: Duration, megabytes: Int, verdict: String) {
    // 13 s of its own and 1 s of its tools in 20 minutes are 1.17% of one core.
    let report = report(own: own, mostMemory: max(1, megabytes) * 1_024 * 1_024)

    #expect(!report.isUnderTheLimits)
    #expect(report.text.hasSuffix("\n" + verdict))
}

/// Both limits are the most that may be: at the limit it is still under.
@Test func atTheLimitsItIsUnderThem() {
    #expect(report(own: .seconds(11), mostMemory: Limits.memoryBytes).isUnderTheLimits)
}

/// Plan 12, D16: with the window open the memory has a limit of its own, and the CPU none.
@Test func withAWindowTheReportNamesItAndTheSecondLimit() {
    let report = report(mostMemory: 70 * 1_024 * 1_024, hasWindow: true)

    #expect(report.isUnderTheLimits)
    #expect(
        report.text == """
            The app ran for 20 min from its start, with its window open, with a record of its own.
            CPU       0.33% of one core: 0.25% its own, 0.08% of the tools it started; no limit is set for it \
            with a window open
            memory    70 MB at its highest, 30 MB at the end; the limit with a window open is 90 MB
            measured  all since the process began, the start of the app too, which costs the most: a shorter \
            run is dearer by the minute. No scan of the disk is in it: the first waits for a click.
            Under the limit of the memory.
            """)
}

@Test func withAWindowOnlyTheSecondLimitOfTheMemoryTurnsItRed() {
    let most = Limits.memoryWithAWindowBytes
    #expect(most == 90 * 1_024 * 1_024)
    #expect(report(mostMemory: most, hasWindow: true).isUnderTheLimits)
    #expect(report(own: .seconds(60), hasWindow: true).isUnderTheLimits)

    let over = report(own: .seconds(60), mostMemory: most + 1, hasWindow: true)
    #expect(!over.isUnderTheLimits)
    #expect(over.text.hasSuffix("\nOver the limit of the memory."))
}
