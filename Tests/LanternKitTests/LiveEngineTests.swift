import Foundation
import Testing

@testable import LanternKit

extension SystemToolRunner {
    /// A slow Mac is no failure of a test: a tool has a minute.
    static let patient = SystemToolRunner(toolsUnder: "", limit: .seconds(60))
}

extension Mac {
    /// This Mac, with a minute for each tool.
    static var realWithPatience: Mac {
        var mac = Mac.real
        mac.processes = PsProcessReader(tools: SystemToolRunner.patient)
        mac.serviceDetail = LaunchctlServiceReader(tools: SystemToolRunner.patient)
        mac.battery = ProfilerBatteryReader(
            tools: SystemToolRunner.patient, registry: IOKitBatteryRegistry())
        mac.drive = DriveReader(tools: SystemToolRunner.patient, log: DrivePlugIn())
        return mac
    }
}

/// The whole engine on the Mac that the tests run on, by its own time, with a folder of the test's own.
struct LiveEngine {
    @Test(.timeLimit(.minutes(5)))
    func readsThisMac() async throws {
        let folder = try TemporaryFolder()
        let engine = try Engine(
            mac: .realWithPatience, folder: folder.url, time: SystemTime(), patience: .seconds(60))
        // With a screen open there is a reading each five seconds. Soon a program of the system uses the CPU.
        await engine.setScreenOpen(true)
        let changes = await engine.changes()

        let run = Task { await engine.run() }
        var isHealthRead = false
        for await change in changes {
            if change == .health { isHealthRead = true }
            let processes = await engine.now?.processes ?? []
            if isHealthRead, processes.contains(where: { $0.app == "macOS" }),
                await engine.services != nil
            {
                break
            }
        }
        run.cancel()
        await run.value

        let now = try #require(await engine.now)
        #expect(now.load.cores >= 1)
        #expect(abs(now.date.timeIntervalSinceNow) < 300)
        let heaviest = try #require(now.processes.first)
        #expect(!heaviest.name.isEmpty && heaviest.cpuTime > .zero && heaviest.over > .zero)
        #expect(try await engine.minutes(over: .day).allSatisfy { $0.start < $0.end })

        let services = try #require(await engine.services)
        #expect(Set(services.map(\.id)).count == services.count)
        #expect(services.contains { $0.isApples && $0.state == .running })
        for service in services {
            #expect(abs(service.since.timeIntervalSinceNow) < 300)
            #expect(service.isApples ? service.runs == nil : service.runs ?? 0 >= 0)
        }
        #expect(await engine.overview.status(of: .hogs) != nil)

        // Not every Mac has a battery, and one may refuse the rest of these.
        let health = await engine.health
        #expect(health.memory?.value.pressure != nil && health.memory?.value.memory != nil)
        #expect(health.heat?.value.secondsAboveNominal == 0)
        #expect(await engine.overview.status(of: .disk) != nil)
        #expect(await engine.overview.status(of: .health) != nil)
        let today = try #require(try await engine.healthTrend(days: 2).last)
        #expect(today.health.memory == health.memory)
        // The free space is asked with each reading of the load, and the record has that of the last reading of the
        // health: only the size of the disk is the same in both.
        #expect(today.health.disk?.value.bytes == health.disk?.value.bytes)
    }
}
