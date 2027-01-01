import Foundation
import Testing

@testable import LanternKit
@testable import LanternTools

/// What the Mac that the tests run on says of a process by its number: the tests' own.
struct LiveProcessCost {
    /// The CPU times are ticks of the mach clock and no nanoseconds. `getrusage` counts in seconds, and is asked before
    /// and after: a tick taken for a nanosecond is some forty times too little on a Mac with an Apple chip. What the other
    /// tests burn meanwhile lies between the two.
    @Test(.timeLimit(.minutes(5)))
    func theCPUTimesAreThoseThatGetrusageGives() throws {
        // A tool that has ended, so that the processes it started have a time.
        _ = PsProcessReader(tools: SystemToolRunner.patient).read()
        let start = try #require(OwnCostReader().read().value).own
        // So much work that a wrong unit cannot pass for a small difference.
        while try #require(OwnCostReader().read().value).own - start < .milliseconds(500) {}

        let before = try #require(OwnCostReader().read().value)
        let usage = try #require(ProcessUsageReader().read(getpid()))
        let after = try #require(OwnCostReader().read().value)

        #expect(usage.cost.own > before.own * 8 / 10)
        #expect(usage.cost.own < after.own * 12 / 10)
        #expect(usage.cost.tools > before.tools * 8 / 10 - .milliseconds(5))
        #expect(usage.cost.tools < after.tools * 12 / 10 + .milliseconds(5))
    }

    @Test func theAgeAndTheMemoryAreThoseOfAProcess() throws {
        let usage = try #require(ProcessUsageReader().read(getpid()))

        #expect(usage.age > .zero)
        #expect(usage.age < .seconds(ProcessInfo.processInfo.systemUptime + 60))
        #expect(usage.cost.memoryBytes > 100_000 && usage.cost.memoryBytes < 1_000_000_000_000)
        #expect(usage.cost.mostMemoryBytes >= usage.cost.memoryBytes)
    }

    @Test func thereIsNothingOfAProcessThatIsNotThere() {
        // More than the highest number that macOS gives.
        #expect(ProcessUsageReader().read(1_000_000) == nil)
    }
}
