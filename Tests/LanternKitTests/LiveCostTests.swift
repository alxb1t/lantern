import Foundation
import Testing

@testable import LanternKit
@testable import LanternTools

/// What a process costs on the Mac that the tests run on. How much that is, no test says: `make cost` does.
struct LiveCost {
    /// `ps` runs as root, and its time counts all the same.
    @Test func aToolCountsWithItsCPUTime() throws {
        let before = try #require(OwnCostReader().read().value)
        let processes = PsProcessReader(tools: SystemToolRunner.patient).read().value
        let after = try #require(OwnCostReader().read().value)

        #expect(processes != nil)
        #expect(after.tools > before.tools)
        #expect(after.own > before.own)
    }

    /// The port is the main thread's, and any thread can ask with it (plan 12, D6). The test is on the main thread.
    @MainActor
    @Test(.timeLimit(.minutes(5)))
    func theMainThreadsTimeIsReadFromAnyThread() async throws {
        let reader = OwnCostReader()
        let before = try #require(reader.read().value).mainThread
        while try #require(reader.read().value).mainThread - before < .milliseconds(50) {}

        let elsewhere = await Task.detached { reader.read().value }.value
        let after = try #require(reader.read().value)

        let seen = try #require(elsewhere).mainThread
        #expect(seen - before >= .milliseconds(50))
        #expect(seen <= after.own)
    }

    @Test func aReaderThatIsMadeElsewhereSaysNothingOfTheMainThread() async throws {
        let cost = await Task.detached { OwnCostReader().read().value }.value

        #expect(try #require(cost).mainThread == .zero)
    }

    @Test func theMemoryIsThatOfAProcess() throws {
        let cost = try #require(OwnCostReader().read().value)

        // More than nothing, and less than the memory of the Mac and its swap.
        #expect(cost.memoryBytes > 100_000 && cost.memoryBytes < 1_000_000_000_000)
        #expect(cost.mostMemoryBytes > 100_000 && cost.mostMemoryBytes < 1_000_000_000_000)
    }

    @Test(.timeLimit(.minutes(5)))
    func theEngineIsMeasuredForAMoment() async throws {
        let folder = try TemporaryFolder()

        let report = try await CostReport.measure(
            .realWithPatience, for: .seconds(2), in: folder.url, time: SystemTime(),
            patience: .seconds(60))

        #expect(report.time >= .seconds(2))
        #expect(report.cost.own > .zero && report.cost.tools > .zero)
        #expect(!report.readings.loads.isEmpty && report.readings.processes > 0)
        #expect(report.readings.onMains + report.readings.onBattery > 0)
        #expect(report.recordAtFirst.bytes > 0 && report.record.bytes >= report.recordAtFirst.bytes)
        #expect(report.text.contains("\ngave way  nothing"))
    }
}
