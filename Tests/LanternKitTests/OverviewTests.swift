import Foundation
import LanternPretend
import Synchronization
import Testing

@testable import LanternKit

// What the engine answers for the popover.

@Test func beforeTheFirstReadingNothingIsKnown() async throws {
    let trial = try EngineTrial()
    #expect(await trial.engine.overview == Overview())
}

@Test func theOverviewIsWhatWasReadLast() async throws {
    let trial = try EngineTrial(load: { _ in 12 })
    await trial.run(for: .seconds(60))

    let overview = await trial.engine.overview
    #expect(overview.now?.load.oneMinute == 12)
    #expect(overview.disk == .read(.pretend))
    #expect(overview.services == .read(UnwellServices()))
    guard case .read(let health) = overview.health else {
        Issue.record("The health was not read")
        return
    }
    #expect(health.battery?.value == .pretend)
}

@Test func whatTheMacDoesNotGiveIsNotAvailable() async throws {
    let trial = try EngineTrial(changing: {
        $0.disk = PretendReader(nil)
        $0.battery = PretendReader(nil)
        $0.drive = PretendReader(nil)
        $0.heat = PretendReader(nil)
        $0.memory = PretendReader(nil)
        $0.pressure = PretendReader(nil)
        $0.userServices = PretendReader(nil)
        $0.systemServices = PretendReader(nil)
    })
    let told = await trial.told(in: .seconds(60))

    let overview = await trial.engine.overview
    #expect(overview.disk == .notAvailable)
    #expect(overview.health == .notAvailable)
    #expect(overview.services == .notAvailable)
    // Who shows it has to hear of that, and once is enough.
    #expect(told.count { $0 == .services([]) } == 1)
}

@Test func unwellServicesAreCountedByKind() async throws {
    let trial = try EngineTrial(changing: {
        $0.systemServices = PretendReader(
            [("a", 1), ("b", 1), ("c", 0)].map { name, code in
                Service(
                    label: "com.acme.\(name)", domain: .system, processID: nil,
                    lastExit: .code(code), program: nil, arguments: [], startsOnDemand: true)
            })
    })
    await trial.run(for: .seconds(1))

    #expect(await trial.engine.overview.services == .read(UnwellServices(failing: 2)))
}

/// The battery takes its time. Until all have answered, that the others are well says nothing of the worst value.
@Test(
    .timeLimit(.minutes(2)),
    arguments: [
        (HeatState.nominal, false), (.critical, true),
    ])
func theHealthWaitsForItsLastValueUnlessOneIsNotWell(heat: HeatState, isTold: Bool) async throws {
    let end = DispatchSemaphore(value: 0)
    defer { end.signal() }
    var mac = Mac.pretend(heat: heat)
    mac.battery = PretendReader {
        end.wait()
        return .pretend
    }
    let folder = try TemporaryFolder()
    let engine = try Engine(mac: mac, folder: folder.url, time: PretendTimeThatStands())
    let run = Task { await engine.run() }
    while await engine.health.heat == nil { try await Task.sleep(for: .milliseconds(5)) }

    let health = await engine.overview.health
    #expect((health != .notReadYet) == isTold)

    end.signal()
    while await engine.overview.health == .notReadYet {
        try await Task.sleep(for: .milliseconds(5))
    }
    run.cancel()
    await run.value
}

/// A time in which nothing is due any more after the start.
private struct PretendTimeThatStands: EngineTime {
    let now = Moment(date: .now, elapsed: .seconds(100), awake: .seconds(100))
    func wait(until elapsed: Duration, tolerance: Duration) async throws {
        try await Task.sleep(for: .seconds(1_000_000))
    }
}

@Test func thereIsNoHistoryUntilTenMinutesAreRecorded() async throws {
    let trial = try EngineTrial()

    await trial.run(for: .seconds(599))
    #expect(await trial.engine.overview.lastHour == nil)

    await trial.run(for: .seconds(1))
    #expect(await trial.engine.overview.lastHour?.count == 10)

    // An hour after, it is the last hour alone.
    await trial.run(for: .seconds(7_200))
    #expect(await trial.engine.overview.lastHour?.count == 60)
}

/// After a night the last hour is almost empty, and still the record has a history.
@Test func aMacThatHasJustWokenHasAHistory() async throws {
    let trial = try EngineTrial(
        time: PretendTime(asleep: [.seconds(700) ..< .seconds(30_000)]))

    await trial.run(for: .seconds(30_001))
    #expect(await trial.engine.overview.lastHour == [])
    await trial.run(for: .seconds(60))
    #expect(await trial.engine.overview.lastHour?.count == 1)
}
