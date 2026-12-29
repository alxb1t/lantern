import Foundation
import LanternPretend
import Testing

@testable import LanternKit

/// The tables of a record of version 1, as it made them, each with a row or two.
private let versionOne = [
    "CREATE TABLE name (id INTEGER PRIMARY KEY, text TEXT NOT NULL UNIQUE)",
    """
    CREATE TABLE minute (
        ends INTEGER PRIMARY KEY, seconds INTEGER NOT NULL, load REAL NOT NULL, cores INTEGER NOT NULL,
        measured INTEGER NOT NULL, over_from INTEGER, over_until INTEGER)
    """,
    """
    CREATE TABLE process (
        minute INTEGER NOT NULL, name INTEGER NOT NULL, app INTEGER, cpu INTEGER NOT NULL,
        memory INTEGER NOT NULL, PRIMARY KEY (minute, name)) WITHOUT ROWID
    """,
    "CREATE TABLE asleep (starts INTEGER PRIMARY KEY, ends INTEGER NOT NULL)",
    "CREATE TABLE cleaning (id INTEGER PRIMARY KEY, at INTEGER NOT NULL)",
    """
    CREATE TABLE service (
        id INTEGER PRIMARY KEY, domain TEXT NOT NULL, label TEXT NOT NULL, UNIQUE (domain, label))
    """,
    """
    CREATE TABLE service_state (
        service INTEGER NOT NULL, starts INTEGER NOT NULL, state INTEGER,
        PRIMARY KEY (service, starts)) WITHOUT ROWID
    """,
    """
    CREATE TABLE health (
        day INTEGER NOT NULL, what TEXT NOT NULL, read INTEGER NOT NULL, value TEXT,
        PRIMARY KEY (day, what)) WITHOUT ROWID
    """,
    "CREATE TABLE crash_day (day INTEGER PRIMARY KEY, reports INTEGER NOT NULL)",
    "PRAGMA user_version = 1",
    "PRAGMA journal_mode = WAL",
    "INSERT INTO name VALUES (1, 'loom'), (2, 'Loom Studio')",
    "INSERT INTO minute VALUES (1798714860, 60, 12.5, 10, 60000, 1798714810, 1798714860)",
    "INSERT INTO process VALUES (1798714860, 1, 2, 30000, 4096)",
    "INSERT INTO asleep VALUES (1798700000, 1798710000)",
    "INSERT INTO cleaning VALUES (1, 1798714860)",
    "INSERT INTO service VALUES (1, 'system', 'com.acme.loomd')",
    "INSERT INTO service_state VALUES (1, 1798714800, 2)",
    """
    INSERT INTO health VALUES
        (20261231, 'battery', 1798714800, '{"capacityPercent":80,"condition":"Good","cycles":244}')
    """,
    "INSERT INTO crash_day VALUES (20261231, 3)",
]

/// What version 2 added to them, with a row.
private let versionTwo =
    versionOne + Record.countTables + [
        "INSERT INTO service_count VALUES (1, 4, 4, 0, 1798714800, 4, 0, 1798714860, 0, NULL)",
        "PRAGMA user_version = 2",
    ]

/// What version 3 added, with a row, and the memory of a day, for which nobody counted the hours yet.
private let versionThree =
    versionTwo + Record.scanTables + [
        "INSERT INTO scan VALUES (1, 1798714000, 1798714060, '{}')",
        """
        INSERT INTO health VALUES
            (20261231, 'memory', 1798714800, '{"pressure":2}')
        """,
        "PRAGMA user_version = 3",
    ]

/// Version 4 added no table: a day of the health gained a figure.
private let versionFour = versionThree + ["PRAGMA user_version = 4"]

/// Each row of those tables, as text.
private func rows(of database: Database) throws -> [String] {
    let tables = [
        ("name", "id, text"),
        ("minute", "ends, seconds, load, cores, measured, over_from, over_until"),
        ("process", "minute, name, app, cpu, memory"), ("asleep", "starts, ends"),
        ("cleaning", "id, at"), ("service", "id, domain, label"),
        ("service_state", "service, starts, state"), ("health", "day, what, read, value"),
        ("crash_day", "day, reports"),
    ]
    return try tables.flatMap { table, columns in
        let quoted = columns.split(separator: ", ").map { "quote(\($0))" }
            .joined(separator: " || ',' || ")
        return try database.rows("SELECT \(quoted) FROM \(table)") {
            "\(table) \($0.text(0) ?? "")"
        }
    }
}

@Test func aRecordOfTheFirstVersionIsCarriedOverWhole() throws {
    let folder = try TemporaryFolder()
    let file = folder.url.appending(path: "lantern.db")
    try folder.write(Data(), to: file)
    let before: [String]
    do {
        let database = try Database(file: file)
        for statement in versionOne { try database.run(statement) }
        before = try rows(of: database)
    }
    #expect(before.count == 10)

    do {
        let record = try Record(folder: folder.url)
        #expect(try record.newestChanges().map(\.id.label) == ["com.acme.loomd"])
        #expect(try record.tallies().isEmpty)
        let id = ServiceID(label: "com.acme.loomd", domain: .system)
        let tally = ServiceTally(runs: 4, isRunning: false, at: Date(second: 1_798_714_860))
        try record.add([], tallies: [(id, tally)])
        #expect(try record.tallies() == [id: tally])
    }

    let database = try Database(file: file)
    #expect(try rows(of: database) == before)
    #expect(try database.rows("PRAGMA user_version") { $0.int(0) } == [5])
}

@Test func aRecordOfTheSecondVersionIsCarriedOverWhole() throws {
    let folder = try TemporaryFolder()
    let file = folder.url.appending(path: "lantern.db")
    try folder.write(Data(), to: file)
    let before: [String]
    let counts: [Int]
    do {
        let database = try Database(file: file)
        for statement in versionTwo { try database.run(statement) }
        before = try rows(of: database)
        counts = try database.rows("SELECT runs FROM service_count") { $0.int(0) }
    }

    do {
        let record = try Record(folder: folder.url)
        #expect(try record.lastScan() == nil)
    }

    let database = try Database(file: file)
    #expect(try rows(of: database) == before)
    #expect(try database.rows("SELECT runs FROM service_count") { $0.int(0) } == counts)
    #expect(try database.rows("PRAGMA user_version") { $0.int(0) } == [5])
}

/// Version 4 adds no table: a day gains a figure (plan 06, D4).
@Test func aRecordOfTheThirdVersionIsCarriedOverWhole() throws {
    let folder = try TemporaryFolder()
    let file = folder.url.appending(path: "lantern.db")
    try folder.write(Data(), to: file)
    let before: [String]
    do {
        let database = try Database(file: file)
        for statement in versionThree { try database.run(statement) }
        before = try rows(of: database)
    }

    do {
        let record = try Record(folder: folder.url)
        let day = Day(number: 20_261_231)
        let memory = try record.health(from: day, to: day).first?.health.memory?.value
        #expect(memory == MemoryUse(pressure: .warning, memory: nil))
    }

    let database = try Database(file: file)
    #expect(try rows(of: database) == before)
    #expect(try database.rows("SELECT ends FROM scan") { $0.int(0) } == [1_798_714_060])
    #expect(try database.rows("PRAGMA user_version") { $0.int(0) } == [5])
}

/// Version 5 adds what was sent of the notifications.
@Test func aRecordOfTheFourthVersionIsCarriedOverWholeAndGainsWhatWasSent() throws {
    let folder = try TemporaryFolder()
    let file = folder.url.appending(path: "lantern.db")
    try folder.write(Data(), to: file)
    let before: [String]
    do {
        let database = try Database(file: file)
        for statement in versionFour { try database.run(statement) }
        before = try rows(of: database)
    }

    do {
        let record = try Record(folder: folder.url)
        #expect(try record.notices() == [:])
        try record.keepNotice("overload", sent: Date(second: 1_798_714_900))
        try record.keepNotice("heat", sent: Date(second: 1_798_714_901))
        try record.keepNotice("overload", sent: Date(second: 1_798_718_500))
        try record.forgetNotice("heat")
    }

    do {
        let record = try Record(folder: folder.url)
        #expect(try record.notices() == ["overload": Date(second: 1_798_718_500)])
    }
    let database = try Database(file: file)
    #expect(try rows(of: database) == before)
    #expect(try database.rows("PRAGMA user_version") { $0.int(0) } == [5])
}

/// The step to the next version, cut off in the middle: half of it stands in the file, with the journal of what it wrote
/// over beside it. The next opening takes it back and does the step anew.
@Test func aStepThatWasCutOffIsDoneAnew() throws {
    let source = try TemporaryFolder()
    let folder = try TemporaryFolder()
    let names = ["lantern.db", "lantern.db-journal"]
    let file = source.url.appending(path: names[0])
    try source.write(Data(), to: file)
    let before: [String]
    do {
        let database = try Database(file: file)
        for statement in versionOne { try database.run(statement) }
        before = try rows(of: database)
        try database.run("PRAGMA journal_mode = DELETE")
        // So little room that what is written goes into the file before the step is over.
        try database.run("PRAGMA cache_size = 1")
        try database.run("PRAGMA cache_spill = 1")
        try database.run("BEGIN IMMEDIATE")
        for statement in Record.countTables + Record.scanTables { try database.run(statement) }
        // As a step that changes what is there would.
        try database.run("UPDATE minute SET load = 99")
        try database.run(
            """
            WITH RECURSIVE more(n) AS (SELECT 10 UNION ALL SELECT n + 1 FROM more WHERE n < 2000)
            INSERT INTO name SELECT n, printf('%0500d', n) FROM more
            """)
        // As a crash leaves them.
        for name in names {
            try FileManager.default.copyItem(
                at: source.url.appending(path: name), to: folder.url.appending(path: name))
        }
        try database.run("ROLLBACK")
    }
    let half = try Data(contentsOf: folder.url.appending(path: names[0]))
    #expect(half.count > 100_000)

    do {
        let record = try Record(folder: folder.url)
        #expect(try record.tallies().isEmpty)
    }

    let database = try Database(file: folder.url.appending(path: names[0]))
    #expect(try rows(of: database) == before)
    #expect(try database.rows("PRAGMA user_version") { $0.int(0) } == [5])
}
