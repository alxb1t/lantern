import Foundation
import LanternPretend
import Testing

@testable import LanternKit

/// What a print says of one service at a time.
private struct Print {
    var runs: Int
    var isRunning = false
    var lastExit = LastExit.code(1)
}

/// A trial with one service that is not Apple's. Its print is asked for with the seconds since the time began.
private func trial(
    in folder: TemporaryFolder? = nil, time: PretendTime = PretendTime(),
    print: @escaping @Sendable (Double) -> Print?
) async throws -> EngineTrial {
    try await EngineTrial(
        in: folder, time: time,
        changing: { mac in
            mac.userServices = PretendReader {
                [
                    Service(
                        label: "com.acme.loom", domain: .user(501), processID: nil,
                        lastExit: print(time.now.elapsed / .seconds(1))?.lastExit ?? .code(1),
                        program: nil, arguments: [], startsOnDemand: nil)
                ]
            }
            mac.systemServices = PretendReader([])
            mac.serviceDetail = PretendServiceDetailReader { _, _ in
                print(time.now.elapsed / .seconds(1)).map {
                    ServiceDetail(
                        definition: nil, state: $0.isRunning ? "running" : "not running",
                        program: nil, runs: $0.runs, lastExit: $0.lastExit)
                }
            }
        })
}

extension EngineTrial {
    fileprivate func counts() async throws -> ServiceCounts {
        try #require(await engine.services?.first?.counts)
    }

    /// Runs, seen, failed.
    fileprivate func numbers() async throws -> [Int] {
        let counts = try await counts()
        return [counts.runs, counts.seenRuns, counts.failedRuns]
    }

    /// The last run: when, in seconds since the time began, and how it ended.
    fileprivate func lastRun() async throws -> String {
        guard let run = try await counts().lastRun else { return "not seen" }
        let start = time.now.date - time.now.elapsed / .seconds(1)
        let at = Int(run.at.timeIntervalSince(start))
        return "\(at) \(run.result.map { "\($0)" } ?? "running")"
    }
}

@Test func atTheFirstSightTheCountIsThatOfMacOSAndNoRunIsSeen() async throws {
    let trial = try await trial { _ in Print(runs: 7) }

    await trial.run(for: .seconds(1))

    #expect(try await trial.numbers() == [7, 0, 0])
    #expect(try await trial.counts().firstSeen == trial.time.now.date - 1)
    #expect(try await trial.lastRun() == "not seen")
}

@Test func aServiceThatFailsOnEachRunHasThreeFailedRunsOfThree() async throws {
    // It runs once an hour, and fails.
    let trial = try await trial { Print(runs: Int($0 / 3_600)) }

    await trial.run(for: .seconds(3 * 3_600 + 30))

    #expect(try await trial.numbers() == [3, 3, 3])
    #expect(try await trial.lastRun() == "10800 code(1)")
    #expect(await trial.engine.services?.map(\.state) == [.failing])
}

/// Of the runs that ended between two readings, macOS says only how the last one did.
@Test func theRunsOfOneReadingEndAsTheLastOfThemDid() async throws {
    let trial = try await trial { time in
        Print(
            runs: time < 60 ? 1 : time < 120 ? 4 : 6, lastExit: time < 120 ? .code(1) : .code(0))
    }

    await trial.run(for: .seconds(150))

    #expect(try await trial.numbers() == [6, 5, 3])
    #expect(try await trial.lastRun() == "120 code(0)")
}

@Test func aRunIsSeenToGoOnAndThenToEnd() async throws {
    let trial = try await trial { time in
        time < 60
            ? Print(runs: 2) : Print(runs: 3, isRunning: time < 300, lastExit: .signal(6))
    }

    await trial.run(for: .seconds(90))
    #expect(try await trial.numbers() == [3, 0, 0])
    #expect(try await trial.lastRun() == "60 running")

    await trial.run(for: .seconds(300))
    #expect(try await trial.numbers() == [3, 1, 1])
    #expect(try await trial.lastRun() == "60 signal(6)")
}

/// After a login macOS counts from the start: the new count is added whole.
@Test func afterALoginTheCountGoesOn() async throws {
    let trial = try await trial { time in
        Print(runs: time < 600 ? 5 : time < 1_200 ? 2 : 3)
    }

    await trial.run(for: .seconds(1_500))

    #expect(try await trial.numbers() == [8, 3, 3])
}

/// macOS runs a job that it missed in a sleep when it wakes: the reading before is a minute of waking time old. The
/// services are read a quarter of a minute after the wake (plan 12, D8).
@Test func aRunRightAfterASleepIsSeen() async throws {
    let time = PretendTime(asleep: [.seconds(100)..<(.seconds(30_000))])
    let trial = try await trial(time: time) { Print(runs: $0 < 1_000 ? 1 : 2) }

    await trial.run(for: .seconds(30_100))

    #expect(try await trial.numbers() == [2, 1, 1])
    #expect(try await trial.lastRun() == "30015 code(1)")
}

/// Ten minutes and more without a print: what ran then, nobody saw.
@Test func aRunThatNobodySawIsInTheCountAlone() async throws {
    let trial = try await trial { time in
        if (200..<900).contains(time) { return nil }
        return Print(runs: time < 100 ? 1 : time < 200 ? 2 : 5)
    }

    await trial.run(for: .seconds(190))
    #expect(try await trial.lastRun() == "120 code(1)")

    await trial.run(for: .seconds(800))
    #expect(try await trial.numbers() == [5, 1, 1])
    #expect(try await trial.lastRun() == "not seen")
}

/// One that is edited and loaded anew while the engine is at work is gone for a while. The engine looked all along, so
/// its first run after that is seen.
@Test func aServiceThatGoesAndComesBackKeepsBeingSeen() async throws {
    let time = PretendTime()
    let trial = try await EngineTrial(
        time: time,
        changing: { mac in
            let isGone: @Sendable () -> Bool = {
                (.seconds(1_000)..<(.seconds(1_100))).contains(time.now.elapsed)
            }
            mac.userServices = PretendReader {
                isGone()
                    ? []
                    : [
                        Service(
                            label: "com.acme.loom", domain: .user(501), processID: nil,
                            lastExit: .code(1), program: nil, arguments: [], startsOnDemand: nil)
                    ]
            }
            mac.systemServices = PretendReader([])
            mac.serviceDetail = PretendServiceDetailReader { _, _ in
                let runs =
                    time.now.elapsed < .seconds(900)
                    ? 1 : time.now.elapsed < .seconds(1_100) ? 2 : 1
                return ServiceDetail(
                    definition: nil, state: "not running", program: nil, runs: runs,
                    lastExit: .code(1))
            }
        })
    await trial.run(for: .seconds(990))
    #expect(try await trial.numbers() == [2, 1, 1])

    await trial.run(for: .seconds(210))

    #expect(try await trial.numbers() == [3, 2, 2])
    #expect(try await trial.lastRun().hasSuffix(" code(1)"))
}

@Test(arguments: [(300.0, [3, 1, 1], "450 code(1)"), (3_000, [3, 0, 0], "not seen")])
func afterANewStartTheTimeSinceTheLastRowCounts(
    pause: Double, numbers: [Int], lastRun: String
) async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    let print: @Sendable (Double) -> Print = { Print(runs: $0 < 150 ? 2 : 3) }
    do {
        let first = try await trial(in: folder, time: time, print: print)
        await first.run(for: .seconds(150))
        #expect(try await first.numbers() == [2, 0, 0])
    }
    time.pass(.seconds(pause))

    let second = try await trial(in: folder, time: time, print: print)
    await second.run(for: .seconds(1))

    #expect(try await second.numbers() == numbers)
    #expect(try await second.counts().firstSeen == time.now.date - time.now.elapsed / .seconds(1))
    #expect(
        try await second.lastRun()
            == (lastRun == "not seen" ? lastRun : "\(150 + Int(pause)) code(1)"))
}

/// A minute in which no count grew writes nothing, also not after a new start.
@Test func whileNoCountGrowsNothingIsWritten() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    let print: @Sendable (Double) -> Print = { _ in Print(runs: 4) }
    do {
        let first = try await trial(in: folder, time: time, print: print)
        await first.run(for: .seconds(120))
    }
    try await folder.engineIsGone()
    let file = folder.url.appending(path: "lantern.db")
    do {
        let database = try Database(file: file)
        try database.run("CREATE TABLE written (what TEXT)")
        for table in ["service_count", "service_state"] {
            for change in ["INSERT", "UPDATE", "DELETE"] {
                try database.run(
                    """
                    CREATE TRIGGER \(table)_\(change) AFTER \(change) ON \(table)
                    BEGIN INSERT INTO written VALUES ('\(table)'); END
                    """)
            }
        }
    }
    do {
        let second = try await trial(in: folder, time: time, print: print)
        await second.run(for: .seconds(3_600))
    }
    try await folder.engineIsGone()

    let database = try Database(file: file)
    #expect(try database.rows("SELECT count(*) FROM written") { $0.int(0) } == [0])
    #expect(try database.rows("SELECT runs FROM service_count") { $0.int(0) } == [4])
}

/// The record may grow no more, as on a full disk, when many services come. A month and a day later it has room again.
@Test(.timeLimit(.minutes(2))) func countsThatCouldNotBeWrittenAreWrittenLater() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    do {
        let trial = try await EngineTrial(
            in: folder, time: time, processes: { manyNames(at: $0) }, mostPages: 27,
            changing: { mac in
                mac.userServices = PretendReader([])
                mac.systemServices = PretendReader {
                    (time.now.elapsed < .seconds(3_000) ? 0..<1 : 0..<300).map {
                        Service(
                            label: "com.acme.spindle-\($0)", domain: .system, processID: nil,
                            lastExit: .code(0), program: nil, arguments: [], startsOnDemand: nil)
                    }
                }
                mac.serviceDetail = PretendServiceDetailReader { _, _ in
                    ServiceDetail(
                        definition: nil, state: "not running", program: nil, runs: 3,
                        lastExit: .code(0))
                }
            })
        await trial.run(for: .seconds(3_600))
        #expect(
            await trial.told(in: .seconds(60)).contains(.notRecorded("database or disk is full")))

        for days in [31.0, 1] {
            time.pass(.seconds(days * 86_400))
            await trial.run(for: .seconds(180))
        }
    }

    try await folder.engineIsGone()
    #expect(try Record(folder: folder.url).tallies().count == 300)
}

/// The counts of a service that is gone stay as long as its history does.
@Test func theCountsOfAServiceGoWithItsHistory() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    do {
        let trial = try await EngineTrial(
            in: folder, time: time,
            changing: { mac in
                mac.userServices = PretendReader([])
                mac.systemServices = PretendReader {
                    (["com.acme.loomd"]
                        + (time.now.elapsed < .seconds(1_000) ? ["com.acme.gone"] : [])).map {
                            Service(
                                label: $0, domain: .system, processID: nil, lastExit: .code(0),
                                program: nil, arguments: [], startsOnDemand: nil)
                        }
                }
                mac.serviceDetail = PretendServiceDetailReader { _, _ in .pretend }
            })
        await trial.run(for: .seconds(2_000))
        #expect(try await trial.engine.recordedTallies().count == 2)
        // The record believes a date that is far from the last one by a day, the first time.
        for days in [31.0, 1] {
            time.pass(.seconds(days * 86_400))
            await trial.run(for: .seconds(180))
        }
        #expect(try await trial.engine.recordedTallies().map(\.key.label) == ["com.acme.loomd"])
    }
}

extension Engine {
    fileprivate func recordedTallies() throws -> [ServiceID: ServiceTally] {
        try record.tallies()
    }
}
