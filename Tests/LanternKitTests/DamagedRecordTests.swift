import Foundation
import LanternPretend
import Testing

@testable import LanternKit

// A record that was damaged, or changed by hand, holds rows that the app never writes. Each is left out, or the value
// in it, and the rest is read as before (plan 11, R1-7).

/// So many seconds before the pretend time begins.
private func ago(_ seconds: Int) -> Int { noticeMorning().second - seconds }

/// A record with two good minutes, a good sleep and a good service, and beside them a row of each kind that cannot be
/// true.
private func damagedRecord() throws -> TemporaryFolder {
    let folder = try TemporaryFolder()
    let record = try Record(folder: folder.url)
    for before in [120, 60] {
        var usage = Usage(over: .seconds(60))
        usage.add("loom", app: "Loom", cpuTime: .seconds(30), residentBytes: 2_048 * 1_024)
        try record.add(
            Minute(
                start: noticeMorning(Double(-before - 60)), end: noticeMorning(Double(-before)),
                load: 2, cores: 10), usage)
    }
    try record.add(asleep: DateInterval(start: noticeMorning(-900), end: noticeMorning(-600)))
    let database = record.database
    // An overload that ends before it begins, and a minute that does.
    try database.run(
        "INSERT INTO minute VALUES (?, 60, 140, 10, 60000, ?, ?)", .int(ago(0)), .int(ago(10)),
        .int(ago(50)))
    try database.run(
        "INSERT INTO minute VALUES (?, -60, 2, 10, 60000, NULL, NULL)", .int(ago(300)))
    // A sleep that ends before it begins.
    try database.run("INSERT INTO asleep VALUES (?, ?)", .int(ago(400)), .int(ago(500)))
    // Memory whose bytes are no number that there is, and CPU time that no minute holds.
    try database.run("INSERT INTO name VALUES (90, 'warp'), (91, 'weft')")
    for minute in [ago(120), ago(60)] {
        try database.run(
            "INSERT INTO process VALUES (?, 90, NULL, 40000, ?)", .int(minute),
            .int(Int.max / 1_000))
        try database.run(
            "INSERT INTO process VALUES (?, 91, NULL, ?, 1024)", .int(minute), .int(Int.max / 2))
    }
    // An exit code and a signal outside 32 bits, and one of each that is in them.
    for (id, label, code, signal) in [
        (1, "com.acme.code", 5_000_000_000, nil), (2, "com.acme.signal", nil, -5_000_000_000),
        (3, "com.acme.loomd", 1, nil), (4, "com.acme.killed", nil, 9),
    ] as [(Int, String, Int?, Int?)] {
        try database.run("INSERT INTO service VALUES (?, 'system', ?)", .int(id), .text(label))
        try database.run("INSERT INTO service_state VALUES (?, ?, 0)", .int(id), .int(ago(60)))
        try database.run(
            "INSERT INTO service_count VALUES (?, 4, 4, 1, ?, 4, 4, ?, ?, ?)", .int(id),
            .int(ago(3_600)), .int(ago(60)), code.map { .int($0) } ?? .null,
            signal.map { .int($0) } ?? .null)
    }
    return folder
}

extension Engine {
    fileprivate var sleeps: [DateInterval] {
        get throws {
            try record.asleep(in: DateInterval(start: .distantPast, end: .distantFuture))
        }
    }

    fileprivate var lastRuns: [String: LastExit?] {
        get throws {
            Dictionary(
                uniqueKeysWithValues: try record.tallies().map {
                    ($0.key.label, $0.value.counts.lastRun?.result)
                })
        }
    }
}

@Test func theEngineStartsOnARecordWithRowsThatCannotBeTrue() async throws {
    let trial = try await EngineTrial(in: try damagedRecord())

    let minutes = try await trial.minutes()
    #expect(minutes.map(\.end) == [-120, -60, 0].map { noticeMorning($0) })
    // Of the last one the stretch is left out, and it is as a row without one: its load was above the limit.
    #expect(
        minutes.map(\.overload) == [
            nil, nil, DateInterval(start: noticeMorning(-60), end: noticeMorning()),
        ])
    #expect(try await trial.engine.peaks(over: .day) == [])
    #expect(
        try await trial.engine.sleeps
            == [DateInterval(start: noticeMorning(-900), end: noticeMorning(-600))])
}

@Test func theFiguresOfSuchRowsAreLeftOutAndTheRestIsRead() async throws {
    let trial = try await EngineTrial(in: try damagedRecord())

    let highest = try await trial.processes()
    #expect(highest.map(\.name).contains("loom"))
    #expect(!highest.map(\.name).contains("warp"))
    #expect(highest.first { $0.name == "loom" }?.residentBytes == 2_048 * 1_024)
    let week = try await trial.engine.cpuTime(over: .week)
    #expect(!week.map(\.name).contains("warp"))
    #expect(week.first { $0.name == "loom" }?.cpuTime == .seconds(60))
    let hogs = await trial.engine.hogs(over: .day)
    #expect(hogs.processes.map(\.name) == ["loom"])
    #expect(hogs.processes.first?.residentBytes == 2_048 * 1_024)
    let lastRuns = try await trial.engine.lastRuns
    #expect(lastRuns["com.acme.code"] == .some(nil))
    #expect(lastRuns["com.acme.signal"] == .some(nil))
    #expect(lastRuns["com.acme.loomd"] == .code(1))
    #expect(lastRuns["com.acme.killed"] == .signal(9))
}

/// Each figure by itself is one that there is, and their sum is not.
@Test func memoryThatAddsUpToMoreThanThereCanBeDoesNotEndTheApp() {
    var usage = Usage(over: .seconds(60))
    usage.add("loom", app: "Loom", cpuTime: .seconds(1), residentBytes: .max - 1)
    usage.add("loom", app: nil, cpuTime: .seconds(1), residentBytes: 2)

    #expect(usage.heaviest.first?.residentBytes == .max)
}

/// A date that no record of Lantern's holds would be written back with the counts, and trap on the way. The counts of a
/// service that were first seen at such a date begin anew, and a last run at one is none.
@Test(arguments: [Int.max - 10, Int.min + 10, -1])
func countsWithADateThatCannotBeAreNotWrittenBack(second: Int) async throws {
    let folder = try TemporaryFolder()
    do {
        let database = try Record(folder: folder.url).database
        for (id, label, firstSeen, lastRun) in [
            (1, "com.acme.first", second, ago(60)), (2, "com.acme.last", ago(3_600), second),
        ] {
            try database.run("INSERT INTO service VALUES (?, 'system', ?)", .int(id), .text(label))
            try database.run("INSERT INTO service_state VALUES (?, ?, 0)", .int(id), .int(ago(60)))
            try database.run(
                "INSERT INTO service_count VALUES (?, 4, 0, 0, ?, 4, 4, ?, 0, NULL)", .int(id),
                .int(firstSeen), .int(lastRun))
        }
    }
    let trial = try await EngineTrial(
        in: folder,
        changing: { mac in
            mac.userServices = PretendReader([])
            mac.systemServices = PretendReader(
                ["com.acme.first", "com.acme.last"].map {
                    Service(
                        label: $0, domain: .system, processID: nil, lastExit: .code(0),
                        program: nil, arguments: [], startsOnDemand: nil)
                })
            mac.serviceDetail = PretendServiceDetailReader { _, _ in
                ServiceDetail(
                    definition: nil, state: "not running", program: nil, runs: 5, lastExit: .code(0)
                )
            }
        })

    await trial.run(for: .seconds(1))

    let services = try #require(await trial.engine.services)
    #expect(services.map(\.counts?.runs) == [5, 5])
    #expect(services.first?.counts?.firstSeen == noticeMorning())
    #expect(services.last?.counts?.firstSeen == noticeMorning(-3_600))
}

/// The scale of a chart takes twice the cores of a row, until the Mac has said its own.
@Test(arguments: [Int.max, Int.max / 2 + 1, 100_001, 0, -10])
func aRowWithCoresThatNoMacHasIsLeftOut(cores: Int) async throws {
    let folder = try TemporaryFolder()
    do {
        let database = try Record(folder: folder.url).database
        for (end, cores) in [(ago(60), 10), (ago(0), cores)] {
            try database.run(
                "INSERT INTO minute VALUES (?, 60, 2, ?, 60000, NULL, NULL)", .int(end), .int(cores)
            )
        }
    }
    // The load is not read yet: the chart has the cores of the last row.
    let trial = try await EngineTrial(in: folder, load: { _ in nil })

    #expect(try await trial.minutes().map(\.end) == [noticeMorning(-60)])
    #expect(await trial.engine.loadDay.cores == 10)
    let limit = LoadScale(cores: await trial.engine.loadDay.cores, loads: []).limit
    #expect(limit == LoadLevel.overloadLimit(cores: 10))
}
