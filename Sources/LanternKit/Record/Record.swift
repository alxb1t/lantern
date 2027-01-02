import Foundation

/// Why a record cannot be gone on with. The file is left as it is.
public enum RecordError: Error, Equatable, CustomStringConvertible {
    /// A later Lantern wrote it, in a form with this number.
    case newer(version: Int)
    case notARecord
    /// Another engine has it open.
    case inUse

    public var description: String {
        switch self {
        case .newer(let version):
            "The record was written by a newer \(Lantern.name): its version is \(version), and this one knows "
                + "\(Record.version)"
        case .notARecord: "\(Record.fileName) is not a record of \(Lantern.name)"
        case .inUse: "Another \(Lantern.name) is using the record"
        }
    }
}

/// The history, in one SQLite file. Only the engine has it.
///
/// Each row goes in as a whole or not at all, so the engine can be stopped at any moment. SQLite keeps what is new in
/// a second file beside it (`-wal`) and moves it over from time to time: a minute costs one small write. What a loss
/// of power can take is the last minutes, never the file.
final class Record {
    static let fileName = "lantern.db"
    static let version = 5

    let database: Database
    /// The number that stands for each name in the rows.
    private var names: [String: Int] = [:]

    /// Opens the record in this folder, or begins one. A test may say how many pages of 4 KB it may have: then SQLite
    /// refuses a row that needs more, as it does when the disk is full.
    ///
    /// A lock that another holds is waited for so long before that says `inUse`: a copy that is ending may not have let
    /// go of it yet. The app holds its lock for good, so only another Lantern can make it wait (plan 12, D4).
    init(
        folder: URL, mostPages: Int? = nil, waitingForALock: Duration = Limits.waitForTheRecord
    ) throws {
        let file = folder.appending(path: Self.fileName)
        if let found = try Self.writtenVersion(of: file), found > Self.version {
            throw RecordError.newer(version: found)
        }
        try DataFolder.makeFile(Self.fileName, in: folder)
        do {
            database = try Database(file: file, waitingForALock: waitingForALock)
            try prepare()
            if let mostPages { try database.run("PRAGMA max_page_count = \(mostPages)") }
        } catch let error as SQLError where error.isBusy {
            throw RecordError.inUse
        }
    }

    /// The version that stands in the first bytes of the file: nothing without a file, or in an empty one. SQLite is
    /// not asked, for it writes beside a file when it opens it. A process that closes a file loses all its locks on
    /// it: a second engine in the same process, which the app never makes, is refused but frees the lock of the first.
    static func writtenVersion(of file: URL) throws -> Int? {
        guard FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) else {
            return nil
        }
        let reading = try FileHandle(forReadingFrom: file)
        defer { try? reading.close() }
        guard let head = try reading.read(upToCount: 100), !head.isEmpty else { return nil }
        guard head.count == 100, head.starts(with: Data("SQLite format 3\0".utf8)) else {
            throw RecordError.notARecord
        }
        // The file format of SQLite: `user_version`, at byte 60, the highest byte first.
        return head[60..<64].reduce(0) { $0 << 8 | Int($1) }
    }

    private func prepare() throws {
        // One engine to a record. SQLite then needs no third file beside it either, and puts what it sorts in memory,
        // not in a folder of the system.
        try database.run("PRAGMA locking_mode = EXCLUSIVE")
        try database.run("PRAGMA temp_store = MEMORY")
        // What is deleted is overwritten: it is not left to be read in the free pages of the file.
        try database.run("PRAGMA secure_delete = ON")
        let found = try database.rows("PRAGMA user_version") { $0.int(0) }.first ?? 0
        // Ours gets its tables and its number at once: a file with tables and no number is another program's.
        let tables = "SELECT 1 FROM sqlite_master LIMIT 1"
        if found == 0, try !database.rows(tables, read: { _ in true }).isEmpty {
            throw RecordError.notARecord
        }
        if found < Self.version {
            // A new version goes straight into the file, never into the one beside it: `writtenVersion` reads it there.
            try database.run("PRAGMA journal_mode = DELETE")
            try database.transaction {
                for table in Self.steps.dropFirst(found).joined() { try database.run(table) }
                try database.run("PRAGMA user_version = \(Self.version)")
            }
        }
        try database.run("PRAGMA journal_mode = WAL")
        try database.run("PRAGMA synchronous = NORMAL")
    }

    /// The tables that each version has added, the first version first: a file gets those of the versions after its own.
    /// Version 4 has no table of its own: each day of the health gained the hours of the memory's pressure (plan 06, D4),
    /// and an older Lantern would write the day without them.
    private static let steps = [tables, countTables, scanTables, [], noticeTables]

    /// The tables of version 1. `starts`, `ends`, `minute`, `over_from` and `over_until` are whole seconds since 1970, `cpu` and `measured` are
    /// in milliseconds, and `memory` is in kilobytes.
    private static let tables =
        [
            // The names of processes and of apps, each once.
            "CREATE TABLE name (id INTEGER PRIMARY KEY, text TEXT NOT NULL UNIQUE)",
            // `over_from` and `over_until` are the time in it with the load above the limit of the overload, when there
            // was one.
            // `measured` is the time over which the CPU time of its processes was gained: that of the row, unless a
            // reading of the processes was missed.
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
            // The stretches in which the Mac slept. A time that is neither here nor in a row has no record.
            "CREATE TABLE asleep (starts INTEGER PRIMARY KEY, ends INTEGER NOT NULL)",
            // One row: when the old rows were last deleted.
            "CREATE TABLE cleaning (id INTEGER PRIMARY KEY, at INTEGER NOT NULL)",
        ] + serviceTables + healthTables

    // MARK: Writing

    /// Adds a row with the heaviest processes of its time.
    func add(_ minute: Minute, _ usage: Usage) throws {
        let end = minute.end.second
        let seconds = Int(minute.end.timeIntervalSince(minute.start).rounded())
        do {
            try database.transaction {
                try forgetRows(since: end - seconds, until: end)
                try database.run(
                    "INSERT INTO minute VALUES (?, ?, ?, ?, ?, ?, ?)", .int(end),
                    .int(seconds), .real(minute.load), .int(minute.cores),
                    .int(usage.over.milliseconds),
                    minute.overload.map { .int($0.start.second) } ?? .null,
                    minute.overload.map { .int($0.end.second) } ?? .null)
                for process in usage.heaviest.prefix(Limits.processesOfAMinute) {
                    try database.run(
                        "INSERT INTO process VALUES (?, ?, ?, ?, ?)", .int(end),
                        .int(id(of: process.name)),
                        process.app.map { .int(try id(of: $0)) } ?? .null,
                        .int(process.cpuTime.milliseconds), .int(process.residentBytes / 1_024))
                }
            }
        } catch {
            // The names that came with this row are not in the file.
            names = [:]
            throw error
        }
    }

    /// Adds a sleep, or makes the one longer that has the same start.
    func add(asleep: DateInterval) throws {
        try database.transaction {
            try forgetRows(since: asleep.start.second, until: asleep.end.second)
            try database.run(
                "INSERT OR REPLACE INTO asleep VALUES (?, ?)", .int(asleep.start.second),
                .int(asleep.end.second))
        }
    }

    /// Makes room for what is known of this time now. Somebody who sets the clock back lives through a time twice:
    /// the later one counts. The row before may end a little after the start: each is rounded by itself, and macOS puts
    /// its clock right.
    private func forgetRows(since start: Int, until end: Int) throws {
        let old = try database.rows(
            "SELECT ends FROM minute WHERE ends = ?1 OR ends > ?2 AND ends - seconds < ?1",
            .int(end), .int(start + Int(Limits.clockIsPutRight / .seconds(1)))
        ) { $0.int(0) }
        for ends in old {
            try database.run("DELETE FROM process WHERE minute = ?", .int(ends))
            try database.run("DELETE FROM minute WHERE ends = ?", .int(ends))
        }
    }

    /// Deletes what is too old, once a day.
    ///
    /// Nobody can say whether a date is right that is far from the last one: the Mac was off for a month, or somebody
    /// has set the clock, and sets it back soon. So it counts as one day later at the most. What is still too old then
    /// goes a day after.
    func clean(at date: Date) throws {
        let day = Limits.cleaning / .seconds(1)
        let last = try database.rows("SELECT at FROM cleaning") { Date(second: $0.int(0)) }.first
        if let last, abs(date.timeIntervalSince(last)) < day { return }
        let today = min(date, (last ?? date) + day)
        try database.transaction {
            try deleteRows(before: today - Limits.rowsAreKept / .seconds(1))
            try database.run("INSERT OR REPLACE INTO cleaning VALUES (1, ?)", .int(date.second))
        }
        // Some of these may be gone.
        names = [:]
    }

    /// Deletes the rows that ended before this, their processes, the names that nothing has any more, and the sleeps
    /// that were over by then; what the services did before; and the names of the programs that crashed before (the
    /// health itself is kept for good). The file keeps its size, and what comes next is written
    /// into the room.
    private func deleteRows(before date: Date) throws {
        let end = SQLValue.int(date.second)
        try database.run("DELETE FROM process WHERE minute < ?", end)
        try database.run("DELETE FROM minute WHERE ends < ?", end)
        try database.run("DELETE FROM asleep WHERE ends < ?", end)
        try database.run(
            """
            DELETE FROM name WHERE id NOT IN (
                SELECT name FROM process UNION SELECT app FROM process WHERE app IS NOT NULL)
            """)
        try deleteChanges(before: end)
        try forgetCrashedPrograms(before: end)
    }

    private func id(of name: String) throws -> Int {
        if let known = names[name] { return known }
        try database.run("INSERT OR IGNORE INTO name (text) VALUES (?)", .text(name))
        let id = try database.rows("SELECT id FROM name WHERE text = ?", .text(name)) { $0.int(0) }
        names[name] = id.first
        return id.first ?? 0
    }

    // MARK: Reading

    // The app writes none of the rows that cannot be true. A file that was damaged or changed has them: each is left
    // out here, or the value in it, so that none ends the app (plan 11, R1-7).

    /// The rows of processes whose figures can be so: memory whose bytes can be counted, and CPU time, in milliseconds,
    /// that can be added up over any stretch. 10¹² of them are 31 years of one core.
    static let possibleUse =
        "memory BETWEEN 0 AND \(Int.max / 1_024) AND cpu BETWEEN 0 AND 1000000000000"

    /// The pages in use, also those that are not in the main file yet.
    func size() throws -> RecordSize {
        func number(_ sql: String) throws -> Int {
            try database.rows(sql) { $0.int(0) }.first ?? 0
        }
        return RecordSize(
            bytes: try number("PRAGMA page_count") * number("PRAGMA page_size"),
            rows: try number("SELECT count(*) FROM minute"),
            serviceChanges: try number(
                """
                SELECT count(*) FROM service_state
                WHERE starts > (SELECT MIN(starts) FROM service_state)
                """))
    }

    /// The rows that lie in a stretch, or partly in it: the two marks are its start and its end.
    private static let inStretch = "ends > ? AND ends - seconds < ?"

    private func marks(of stretch: DateInterval) -> (SQLValue, SQLValue) {
        (.real(stretch.start.timeIntervalSince1970), .real(stretch.end.timeIntervalSince1970))
    }

    /// The oldest first.
    func minutes(in stretch: DateInterval) throws -> [Minute] {
        let (start, end) = marks(of: stretch)
        return try database.rows(
            "\(Self.selectMinutes) AND \(Self.inStretch) ORDER BY ends",
            start, end, read: Self.minute)
    }

    /// The oldest row.
    func firstMinute() throws -> Minute? {
        try database.rows(
            "\(Self.selectMinutes) ORDER BY ends LIMIT 1", read: Self.minute
        ).first
    }

    /// The newest row.
    func lastMinute() throws -> Minute? {
        try database.rows(
            "\(Self.selectMinutes) ORDER BY ends DESC LIMIT 1", read: Self.minute
        ).first
    }

    /// The rows of the overloads that a peak of the time from `start` to `end` can be made of, the oldest first: those
    /// that end in it, and before it those that go on to them without a pause that ends a peak, as far back as they
    /// go (plan 12, R3-5). A row has a stretch of an overload written to it: one from before the limit moved may have one
    /// and give none.
    func overloadedMinutes(from start: Date, until end: Date) throws -> [Minute] {
        // No row and no pause is measured more finely than the clock of the Mac is put right.
        var reached = start - Self.clockStep
        var rows = try overloaded(from: reached.second, through: end.second)
        var earliest = rows.compactMap(\.overload?.start).min()
        // A step back for as long as the earliest overload that was found lets one before it be of the same peak.
        while let next = earliest.map({ $0 - Limits.peakIsOver / .seconds(1) - Self.clockStep }),
            next < reached
        {
            let before = try overloaded(from: next.second, through: reached.second - 1)
            rows = before + rows
            reached = next
            earliest = before.compactMap(\.overload?.start).min() ?? earliest
        }
        return rows
    }

    private func overloaded(from first: Int, through last: Int) throws -> [Minute] {
        try database.rows(Self.selectOverloaded, .int(first), .int(last), read: Self.minute)
    }

    static var selectOverloaded: String {
        "\(selectMinutes) AND over_from IS NOT NULL AND ends BETWEEN ? AND ? ORDER BY ends"
    }

    /// The columns that `minute` reads, of the rows that do not end before they begin and have cores that a Mac can
    /// have. The last one is the load of the row before, when the overload of this one begins
    /// where that row ended and was still on there.
    private static let selectMinutes = """
        SELECT ends, seconds, load, cores, over_from, over_until,
            (SELECT earlier.load FROM minute AS earlier
             WHERE earlier.ends BETWEEN minute.over_from - \(Int(clockStep)) AND minute.over_from + \(Int(clockStep))
                AND minute.over_from <= minute.ends - minute.seconds AND earlier.ends < minute.ends
                AND earlier.over_until = earlier.ends
             ORDER BY earlier.ends DESC LIMIT 1)
        FROM minute WHERE seconds >= 0 AND cores BETWEEN 1 AND \(Limits.mostCores)
        """

    private static let clockStep = Limits.clockIsPutRight / .seconds(1)

    private static func minute(_ row: Statement) -> Minute {
        let end = Date(second: row.int(0))
        let start = end - Double(row.int(1))
        let load = row.real(2)
        let cores = row.int(3)
        // What is written there is the answer of the limit of that time (plan 10, D9). It is read only when the load of
        // the row is above the limit in force. An overload also ends in the row after its last one, which saw the load
        // below the limit: that end is read when the row before it is such a one.
        let isBacked =
            LoadLevel(load, cores: cores).isOverloaded
            || !row.isNull(6) && LoadLevel(row.real(6), cores: cores).isOverloaded
        let overload =
            row.isNull(4) || !isBacked || row.int(5) < row.int(4)
            ? nil : DateInterval(start: Date(second: row.int(4)), end: Date(second: row.int(5)))
        return Minute(start: start, end: end, load: load, cores: cores, overload: overload)
    }

    /// The stretches in which the Mac slept, and which lie in this one or partly in it, the oldest first.
    func asleep(in stretch: DateInterval) throws -> [DateInterval] {
        let (start, end) = marks(of: stretch)
        return try database.rows(
            "SELECT starts, ends FROM asleep WHERE ends > ? AND starts < ? AND ends >= starts ORDER BY starts",
            start, end
        ) { DateInterval(start: Date(second: $0.int(0)), end: Date(second: $0.int(1))) }
    }

    /// The processes of these rows, with the names in words.
    private static let processesInStretch = """
        FROM minute JOIN process ON minute = ends JOIN name ON name.id = process.name
            LEFT JOIN name AS app ON app.id = process.app
        WHERE \(inStretch) AND \(possibleUse)
        """

    /// Each process in the row in which it used the most CPU, the heaviest first.
    func highest(in stretch: DateInterval) throws -> [ProcessUse] {
        let (start, end) = marks(of: stretch)
        // With one MAX in it, SQLite takes the other columns from the row that has it.
        return try database.rows(
            """
            SELECT name.text, app.text, cpu, measured, memory, MAX(1.0 * cpu / measured) AS cores
            \(Self.processesInStretch) GROUP BY process.name ORDER BY cores DESC, name.text
            """, start, end
        ) { row in
            ProcessUse(
                name: row.text(0) ?? "", app: row.text(1), cpuTime: .milliseconds(row.int(2)),
                over: .milliseconds(row.int(3)), residentBytes: row.int(4) * 1_024)
        }
    }

    /// Each process with all that it used, the most first. Its memory is the highest of the rows.
    func total(in stretch: DateInterval) throws -> [ProcessUse] {
        let (start, end) = marks(of: stretch)
        let measured = try database.rows(
            "SELECT SUM(measured) FROM minute WHERE \(Self.inStretch)", start, end
        ) { $0.int(0) }
        var total = Usage(over: .milliseconds(measured.first ?? 0))
        let rows = try database.rows(
            """
            SELECT name.text, app.text, SUM(cpu), MAX(memory)
            \(Self.processesInStretch) GROUP BY process.name, process.app
            """, start, end
        ) { row in
            var usage = Usage()
            usage.add(
                row.text(0) ?? "", app: row.text(1), cpuTime: .milliseconds(row.int(2)),
                residentBytes: row.int(3) * 1_024)
            return usage
        }
        for usage in rows { total.append(usage) }
        return total.heaviest
    }
}

extension Date {
    init(second: Int) {
        self.init(timeIntervalSince1970: Double(second))
    }

    /// The nearest whole second since 1970.
    var second: Int { Int(timeIntervalSince1970.rounded()) }

    /// As the record keeps it.
    var wholeSecond: Date { Date(second: second) }
}

extension Duration {
    fileprivate var milliseconds: Int { Int((self / .milliseconds(1)).rounded()) }
}
