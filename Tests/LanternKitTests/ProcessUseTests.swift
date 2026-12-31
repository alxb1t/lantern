import Foundation
import LanternKit
import LanternPretend
import Testing

/// The CPU time by name that a minute's row has, when these ran in it.
private func cpuTimes(
    load: Double = 1, minutes: Int = 1,
    of processes: @escaping @Sendable (Duration) -> [RunningProcess]?
) async throws -> [String: Duration] {
    let trial = try await EngineTrial(load: { _ in load }, processes: processes)
    await trial.run(for: .seconds(60 * minutes))
    return Dictionary(
        uniqueKeysWithValues: try await trial.engine.cpuTime(over: .hour).map {
            ($0.name, $0.cpuTime)
        })
}

private func process(_ id: Int32, _ name: String, _ cpuTime: Duration) -> RunningProcess {
    RunningProcess(
        id: id, parent: 1, user: 501, residentBytes: 1_024, cpuTime: cpuTime,
        path: "/opt/acme/bin/\(name)")
}

@Test func whatRanBeforeTheFirstReadingIsNotCounted() async throws {
    let used = try await cpuTimes { time in
        [process(20, "loom", .seconds(5_000) + time / 2), process(21, "weaver", .seconds(400))]
    }

    #expect(used == ["loom": .seconds(30)])
}

@Test func aProcessBornSinceTheLastReadingCountsWithAllItsTime() async throws {
    let used = try await cpuTimes { time in
        time == .zero
            ? [process(20, "loom", .seconds(9))]
            : [process(20, "loom", .seconds(9)), process(30, "weaver", .seconds(12))]
    }

    #expect(used == ["weaver": .seconds(12)])
}

@Test(arguments: [
    // It has less than the one before it had: all of it is its own.
    (Duration.seconds(7), Duration.seconds(7)),
    // It has more, and is not told from one that went on: never more than it used, and never less than nothing.
    (.seconds(5_010), .seconds(10)),
])
func aNumberUsedAgainGivesNoFalseGain(cpuTime: Duration, gained: Duration) async throws {
    let used = try await cpuTimes { time in
        [time == .zero ? process(20, "loom", .seconds(5_000)) : process(20, "weaver", cpuTime)]
    }

    #expect(used == ["weaver": gained])
}

/// Compilers of a build: each lives for 8 seconds, on one core, and four of them run at any time.
private func compilers(at time: Duration) -> [RunningProcess] {
    (0..<4).map { lane in
        let age = time + .seconds(2 * lane)
        let number = Int(age / .seconds(8))
        return process(
            Int32(1_000 + number * 4 + lane), "weaverc", age - .seconds(8 * number) + .seconds(1))
    }
}

@Test func whileBusyProcessesThatLiveForSecondsAreCaught() async throws {
    let busy = try #require(try await cpuTimes(load: 190, of: compilers)["weaverc"])
    let calm = try #require(try await cpuTimes(load: 1, of: compilers)["weaverc"])

    // Those that end between two readings are lost, so this is less than the 240 seconds that were used.
    #expect(busy > calm * 4)
}

@Test func aRowHasTheFifteenHeaviest() async throws {
    let trial = try await EngineTrial(processes: { time in
        (1...20).map { process($0, "loom\($0)", time * Double($0) / 100) }
    })
    await trial.run(for: .seconds(60))

    let recorded = try await trial.processes()

    #expect(recorded.map(\.name) == (6...20).reversed().map { "loom\($0)" })
    // What is shown now has them all.
    #expect(await trial.engine.now?.processes.count == 20)
}

@Test func theMemoryOfARowIsTheHighestThatAllHadTogether() async throws {
    let programs = [
        PretendProgram(id: 20, path: "/opt/acme/bin/loom", cores: 1, residentBytes: 1_024),
        PretendProgram(
            id: 21, path: "/opt/acme/bin/loom", cores: 1, residentBytes: 4_096,
            life: .seconds(15) ..< .seconds(45)),
    ]
    let trial = try await EngineTrial(load: { _ in 70 }, processes: { programs.running(at: $0) })
    await trial.run(for: .seconds(60))

    #expect(try await trial.processes().map(\.residentBytes) == [5_120])
}

/// The CPU of the next reading was gained over two minutes, and its row says so: it does not look like twice as much.
@Test func aMissedReadingOfTheProcessesMakesNoPeak() async throws {
    let trial = try await EngineTrial(processes: { time in
        time == .seconds(60) ? nil : [process(20, "loom", time / 2)]
    })
    await trial.run(for: .seconds(180))

    #expect(try await trial.minutes().count == 3)
    let recorded = try await trial.processes()
    #expect(recorded.map(\.cores) == [0.5])
    #expect(try await trial.engine.cpuTime(over: .hour).map(\.cpuTime) == [.seconds(90)])
}

// MARK: The app of a process

private struct AppCase: Sendable, CustomTestStringConvertible {
    let path: String
    var parents: [String] = []
    let app: String?

    var testDescription: String { ([path] + parents).joined(separator: " < ") }
}

@Test(arguments: [
    AppCase(path: "/Applications/Loom Studio.app/Contents/MacOS/Loom Studio", app: "Loom Studio"),
    AppCase(
        path:
            "/Applications/Loom.app/Contents/Frameworks/Loom Helper.app/Contents/MacOS/Loom Helper",
        app: "Loom"),
    AppCase(
        path: "/opt/acme/bin/weaverc",
        parents: [
            "/usr/bin/make", "/bin/zsh", "/Applications/Shuttle.app/Contents/MacOS/Shuttle",
            "/sbin/launchd",
        ], app: "Shuttle"),
    // A tool of the system belongs to the app that started it, and its daemons to macOS.
    AppCase(
        path: "/usr/bin/grep", parents: ["/Applications/Shuttle.app/Contents/MacOS/Shuttle"],
        app: "Shuttle"),
    AppCase(path: "/usr/libexec/shuttled", parents: ["/sbin/launchd"], app: "macOS"),
    AppCase(path: "/usr/local/bin/loomd", parents: ["/sbin/launchd"], app: nil),
    AppCase(path: "loomd", app: nil),
    AppCase(path: "/opt/acme/loom.app", app: nil),
])
private func aProcessBelongsToAnApp(example: AppCase) async throws {
    let trial = try await EngineTrial(processes: { time in
        ([example.path] + example.parents).enumerated().map { place, path in
            // The last has a parent that is not there any more.
            RunningProcess(
                id: Int32(100 - place), parent: Int32(99 - place), user: 501, residentBytes: 1_024,
                cpuTime: place == 0 ? time : .zero, path: path)
        }
    })
    await trial.run(for: .seconds(60))

    let recorded = try await trial.processes()
    #expect(recorded.count == 1)
    #expect(recorded.first?.app == example.app)
}

/// Numbers that are used again can make a ring of parents.
@Test(.timeLimit(.minutes(1)))
func parentsInARingLeadToNoApp() async throws {
    let trial = try await EngineTrial(processes: { time in
        [(20, 21), (21, 20)].map { id, parent in
            RunningProcess(
                id: id, parent: parent, user: 501, residentBytes: 1_024, cpuTime: time,
                path: "/opt/acme/bin/loom")
        }
    })
    await trial.run(for: .seconds(60))

    #expect(try await trial.processes().map(\.app) == [nil])
}

@Test func aNameOfMoreAppsBelongsToTheOneThatUsedTheMost() async throws {
    let trial = try await EngineTrial(processes: { time in
        [("Loom", 0.2), ("Shuttle", 0.3), ("Loom", 0.2)].enumerated().map { place, part in
            RunningProcess(
                id: Int32(20 + place), parent: 1, user: 501, residentBytes: 1_024,
                cpuTime: time * part.1, path: "/Applications/\(part.0).app/Contents/MacOS/weaver")
        }
    })
    await trial.run(for: .seconds(60))

    #expect(
        try await trial.processes() == [
            ProcessUse(
                name: "weaver", app: "Loom", cpuTime: .seconds(42), over: .seconds(60),
                residentBytes: 3_072)
        ])
}
