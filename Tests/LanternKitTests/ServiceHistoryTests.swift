import Foundation
import LanternPretend
import Testing

@testable import LanternKit

private func service(_ label: String, id: Int32? = nil, lastExit: LastExit = .code(0)) -> Service {
    Service(
        label: label, domain: .system, processID: id, lastExit: lastExit, program: nil,
        arguments: [], startsOnDemand: nil)
}

/// A trial whose Mac has these services of the system, by the seconds since the time began.
private func trial(
    in folder: TemporaryFolder? = nil, time: PretendTime = PretendTime(),
    services: @escaping @Sendable (Double) -> [Service]
) async throws -> EngineTrial {
    try await EngineTrial(
        in: folder, time: time, onMains: { _ in false },
        changing: { mac in
            mac.userServices = PretendReader(nil)
            mac.systemServices = PretendReader { services(time.now.elapsed / .seconds(1)) }
            mac.serviceDetail = PretendServiceDetailReader { _, _ in
                ServiceDetail(
                    definition: nil, state: "not running", program: nil, runs: 1,
                    lastExit: .code(1))
            }
        })
}

extension EngineTrial {
    fileprivate func since(_ label: String) async throws -> Double {
        let service = try #require(await engine.services?.first { $0.id.label == label })
        return service.since.timeIntervalSince(time.now.date) + time.now.elapsed / .seconds(1)
    }
}

@Test func afterARestartAStateGoesOnWhenItIsTheSame() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    let services: @Sendable (Double) -> [Service] = {
        [
            service("com.acme.loomd", lastExit: .code(1)),
            service("com.apple.shuttled", id: $0 < 1_000 ? 77 : nil),
            service($0 < 1_000 ? "com.acme.old" : "com.acme.new"),
        ]
    }
    do {
        let first = try await trial(in: folder, time: time, services: services)
        await first.run(for: .seconds(600))
        #expect(try await first.since("com.apple.shuttled") == 0)
    }
    time.pass(.seconds(10_000))

    let second = try await trial(in: folder, time: time, services: services)
    await second.run(for: .seconds(301))

    #expect(try await second.since("com.acme.loomd") == 0)
    #expect(try await second.since("com.apple.shuttled") == 10_600)
    #expect(try await second.since("com.acme.new") == 10_600)
    #expect(await second.engine.services?.count == 3)
}

/// Only what changed is written, whatever the readings.
@Test func theRecordHoldsTheChangesOnly() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    do {
        let trial = try await trial(in: folder, time: time) { time in
            [
                service("com.acme.loomd"),
                // Another process each time, and one state.
                service("com.apple.spindled", id: Int32(time / 300) + 400),
                service("com.apple.shuttled", id: time < 3_000 || time > 6_000 ? 77 : nil),
            ]
        }
        await trial.run(for: .seconds(9_000))
    }

    try await folder.engineIsGone()
    let rows = try Database(file: folder.url.appending(path: "lantern.db")).rows(
        """
        SELECT domain || '/' || label || ' ' || state || ' ' || (starts - (SELECT MIN(starts) FROM service_state))
        FROM service_state JOIN service ON service.id = service ORDER BY label, starts
        """
    ) { $0.text(0) }
    #expect(
        rows == [
            "system/com.acme.loomd 0 0", "system/com.apple.shuttled 1 0",
            "system/com.apple.shuttled 0 3000", "system/com.apple.shuttled 1 6300",
            "system/com.apple.spindled 1 0",
        ])
}

/// An app that starts again in the middle of a crash loop has seen none of its failed starts.
@Test(arguments: [
    (60.0, LastExit.code(1), ServiceState.crashLooping), (3_000, .code(1), .failing),
    (60, .code(0), .idle),
])
func aCrashLoopGoesOnAfterAShortRestart(
    pause: Double, lastExit: LastExit, state: ServiceState
) async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    let runs: @Sendable (Double) -> Int = { min(Int($0 / 60), 20) }
    func trial(lastExit: LastExit) async throws -> EngineTrial {
        try await EngineTrial(
            in: folder, time: time,
            changing: { mac in
                mac.userServices = PretendReader(nil)
                mac.systemServices = PretendReader([service("com.acme.loomd", lastExit: lastExit)])
                mac.serviceDetail = PretendServiceDetailReader { _, _ in
                    ServiceDetail(
                        definition: nil, state: "not running", program: nil,
                        runs: runs(time.now.elapsed / .seconds(1)), lastExit: lastExit)
                }
            })
    }
    do {
        let first = try await trial(lastExit: .code(1))
        await first.run(for: .seconds(1_200))
        #expect(await first.engine.services?.map(\.state) == [.crashLooping])
    }
    time.pass(.seconds(pause))

    let second = try await trial(lastExit: lastExit)
    await second.run(for: .seconds(1))
    #expect(await second.engine.services?.map(\.state) == [state])
    #expect(
        try await second.since("com.acme.loomd") == (state == .crashLooping ? 300 : 1_200 + pause))
    // It starts no more, and ten minutes say so.
    await second.run(for: .seconds(601))
    #expect(await second.engine.services?.map(\.state) != [.crashLooping])
}

/// Somebody sets the clock back: the state that came last is still the one that the record gives.
@Test func aChangeAfterTheClockWasSetBackIsTheNewest() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    let services: @Sendable (Double) -> [Service] = {
        [service("com.apple.shuttled", id: (300..<900).contains($0) ? 77 : nil)]
    }
    do {
        let first = try await trial(in: folder, time: time, services: services)
        await first.run(for: .seconds(601))
        time.setClock(by: -86_400)
        await first.run(for: .seconds(301))
        #expect(await first.engine.services?.map(\.state) == [.idle])
    }

    let second = try await trial(in: folder, time: time, services: services)
    await second.run(for: .seconds(301))
    #expect(await second.engine.services?.map(\.state) == [.idle])
    #expect(try await second.since("com.apple.shuttled") == 900)
}

@Test func afterThirtyDaysTheNewestChangeOfEachServiceIsLeft() async throws {
    let day = 86_400.0
    let folder = try TemporaryFolder()
    let time = PretendTime()
    let services: @Sendable (Double) -> [Service] = { time in
        [
            service("com.apple.shuttled", id: Int(time / 600).isMultiple(of: 2) ? 77 : nil),
            service("com.acme.loomd"),
        ] + (time < 1_000 ? [service("com.acme.gone")] : [])
    }
    do {
        let trial = try await trial(in: folder, time: time) { services(min($0, 6_300)) }
        await trial.run(for: .seconds(9_000))
        time.pass(.seconds(29 * day))
        await trial.run(for: .seconds(1_000))
        time.pass(.seconds(2 * day))
        await trial.run(for: .seconds(1_000))
        #expect(try await trial.since("com.acme.loomd") == 0)
        #expect(try await trial.since("com.apple.shuttled") == 6_000)
    }

    try await folder.engineIsGone()
    let database = try Database(file: folder.url.appending(path: "lantern.db"))
    #expect(
        try database.rows(
            "SELECT label FROM service_state JOIN service ON service.id = service ORDER BY label"
        ) { $0.text(0) } == ["com.acme.loomd", "com.apple.shuttled"])
    #expect(try database.rows("SELECT count(*) FROM service") { $0.int(0) } == [2])
}

extension EngineTrial {
    /// Runs on, and gives the services that were told of with each reading that had something new.
    fileprivate func toldServices(in seconds: Double) async -> [[String]] {
        await told(in: .seconds(seconds)).compactMap { change in
            guard case .services(let services) = change else { return nil }
            return services.map { "\($0.id.label) \($0.state)" }
        }
    }
}

/// A screen hears of what is new, and of the services that are in another state.
@Test func aNewStateIsTold() async throws {
    let trial = try await trial { time in
        [
            service("com.apple.shuttled", id: 77),
            service("com.acme.loomd", id: time < 900 ? 400 : nil, lastExit: .code(1)),
        ]
    }

    // All is well at first: there is something to show, and nothing to look at.
    #expect(await trial.toldServices(in: 1) == [[]])
    #expect(await trial.toldServices(in: 800) == [])
    #expect(await trial.toldServices(in: 300) == [["com.acme.loomd failing"]])
}

/// Each engine tells of what is not well as it begins, also when the record knows it already. A Mac has a thousand
/// quiet services: of those nothing is told before one is in another state.
@Test func afterARestartWhatIsNotWellIsToldAgain() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    let services: @Sendable (Double) -> [Service] = {
        [
            service("com.acme.loomd", lastExit: .code(1)),
            service("com.apple.shuttled", id: $0 < 1_400 ? 77 : nil),
            service("com.apple.spindled", id: $0 < 1_000 ? 78 : nil),
        ]
    }
    do {
        let first = try await trial(in: folder, time: time, services: services)
        #expect(await first.toldServices(in: 301) == [["com.acme.loomd failing"]])
    }
    time.pass(.seconds(899))

    let second = try await trial(in: folder, time: time, services: services)
    #expect(await second.toldServices(in: 1) == [["com.acme.loomd failing"]])
    #expect(try await second.since("com.acme.loomd") == 0)
    #expect(await second.toldServices(in: 300) == [["com.apple.shuttled idle"]])
}

/// Its row comes at its time, and the services when they are there.
@Test(.timeLimit(.minutes(2)))
func aPrintThatHangsHoldsUpNoOther() async throws {
    let isOver = DispatchSemaphore(value: 0)
    defer { isOver.signal() }
    let asked = Counter()
    var mac = Mac.pretend()
    mac.serviceDetail = PretendServiceDetailReader { _, _ in
        asked.add()
        isOver.wait()
        isOver.signal()
        return .pretend
    }
    let time = PretendTime()
    let folder = try TemporaryFolder()
    let engine = try Engine(mac: mac, folder: folder.url, time: time, patience: .seconds(60))

    time.give(.seconds(600))
    await engine.run()

    #expect(try await engine.minutes(over: .hour).count == 10)
    #expect(await engine.services == nil)
    #expect(asked.value <= 1)

    isOver.signal()
    time.beforeEachWait { [weak engine] in await engine?.settle() }
    while await engine.services == nil {
        time.give(.seconds(60))
        await engine.run()
    }
    #expect(await engine.services?.count == 2)
}

/// The record may grow no more, as on a full disk, when many services come. A month and a day later it has room again.
@Test(.timeLimit(.minutes(2))) func whatCouldNotBeWrittenIsWrittenLater() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    do {
        let trial = try await EngineTrial(
            in: folder, time: time, processes: { manyNames(at: $0) }, mostPages: 25,
            changing: { mac in
                mac.userServices = PretendReader([])
                mac.systemServices = PretendReader {
                    [service("com.apple.shuttled")]
                        + (time.now.elapsed < .seconds(3_000)
                            ? [] : (0..<300).map { service("com.apple.spindled-\($0)") })
                }
            })
        await trial.run(for: .seconds(3_600))
        #expect(
            await trial.told(in: .seconds(60)).contains(
                .notRecorded("database or disk is full")))

        for days in [31.0, 1] {
            time.pass(.seconds(days * 86_400))
            await trial.run(for: .seconds(180))
        }
    }

    try await folder.engineIsGone()
    let record = try Record(folder: folder.url)
    let changes = try record.newestChanges().filter { $0.id.label.contains("spindled") }
    #expect(changes.count == 300)
    let start = time.now.date - time.now.elapsed / .seconds(1)
    #expect(changes.allSatisfy { $0.since == start + 3_000 })
}
