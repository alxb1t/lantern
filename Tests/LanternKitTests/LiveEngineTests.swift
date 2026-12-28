import Foundation
import Testing

@testable import LanternKit

/// The whole engine on the Mac that the tests run on, by its own time, with a folder of the test's own.
struct LiveEngine {
    @Test(.timeLimit(.minutes(5)))
    func readsThisMac() async throws {
        let folder = try TemporaryFolder()
        // A slow Mac is no failure here: the tools and the readings have a minute.
        var mac = Mac.real
        mac.processes = PsProcessReader(
            tools: SystemToolRunner(toolsUnder: "", limit: .seconds(60)))
        let engine = try Engine(
            mac: mac, folder: folder.url, time: SystemTime(), patience: .seconds(60))
        // With a screen open there is a reading each five seconds. Soon a program of the system uses the CPU.
        await engine.setScreenOpen(true)
        let changes = await engine.changes()

        let run = Task { await engine.run() }
        for await change in changes where change == .processes {
            if await engine.now?.processes.contains(where: { $0.app == "macOS" }) == true { break }
        }
        run.cancel()
        await run.value

        let now = try #require(await engine.now)
        #expect(now.load.cores >= 1)
        #expect(abs(now.date.timeIntervalSinceNow) < 300)
        let heaviest = try #require(now.processes.first)
        #expect(!heaviest.name.isEmpty && heaviest.cpuTime > .zero && heaviest.over > .zero)
        #expect(try await engine.minutes(over: .day).allSatisfy { $0.start < $0.end })
    }
}
