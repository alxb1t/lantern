import Foundation

/// The health of each day, kept for good.
extension Record {
    /// `day` is the `number` of a `Day`. `value` is the last reading of the day as JSON, and nothing when it was only
    /// asked for. So a value can gain a figure without a new version of the record.
    static let healthTables = [
        """
        CREATE TABLE health (
            day INTEGER NOT NULL, what TEXT NOT NULL, read INTEGER NOT NULL, value TEXT,
            PRIMARY KEY (day, what)) WITHOUT ROWID
        """,
        "CREATE TABLE crash_day (day INTEGER PRIMARY KEY, reports INTEGER NOT NULL)",
    ]

    /// The first day that the table of the health has a row of.
    func healthBegan() throws -> Day? {
        try database.rows("SELECT MIN(day) FROM health") { $0.int(0) }
            .first.flatMap { $0 == 0 ? nil : Day(number: $0) }
    }

    /// Notes that a value is asked for on this day. Says no when that was noted already.
    func noteAsked(_ value: HealthValue, on day: Day, at date: Date) throws -> Bool {
        let isAsked = try database.rows(
            "SELECT 1 FROM health WHERE day = ? AND what = ?", .int(day.number),
            .text(value.rawValue)
        ) { _ in true }
        guard isAsked.isEmpty else { return false }
        try database.run(
            "INSERT INTO health VALUES (?, ?, ?, NULL)", .int(day.number), .text(value.rawValue),
            .int(date.second))
        return true
    }

    /// Keeps a reading, in the place of an earlier one of the same day.
    func keep<Value: Codable>(_ dated: Dated<Value>, as value: HealthValue, on day: Day) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = .sortedKeys
        let json = String(decoding: try encoder.encode(dated.value), as: UTF8.self)
        try database.run(
            "INSERT OR REPLACE INTO health VALUES (?, ?, ?, ?)", .int(day.number),
            .text(value.rawValue), .int(dated.date.second), .text(json))
    }

    /// Keeps how many crash reports each day has. A lower count is not taken: macOS clears old reports away.
    func keepCrashReports(_ days: [(day: Day, reports: Int)]) throws {
        try database.transaction {
            for (day, reports) in days {
                try database.run(
                    """
                    INSERT INTO crash_day VALUES (?, ?)
                    ON CONFLICT DO UPDATE SET reports = excluded.reports
                    WHERE excluded.reports > reports
                    """, .int(day.number), .int(reports))
            }
        }
    }

    /// Takes the name of the crashed program out of each day of crashes that was read before this: the count stays
    /// (plan 11, D10). It is a part of `deleteRows`. A value that is no JSON is left as it is, for SQLite's functions
    /// would give up on it, and the clean with it.
    func forgetCrashedPrograms(before end: SQLValue) throws {
        try database.run(
            """
            UPDATE health SET value = json_remove(value, '$.newest')
            WHERE what = ? AND read < ?
                AND CASE WHEN json_valid(value) THEN json_type(value, '$.newest') IS NOT NULL END
            """, .text(HealthValue.crashes.rawValue), end)
    }

    /// The days from one to the other of which something is known, the oldest first.
    func health(from first: Day, to last: Day) throws -> [HealthDay] {
        let (first, last) = (SQLValue.int(first.number), SQLValue.int(last.number))
        var health: [Day: Health] = [:]
        let rows = try database.rows(
            """
            SELECT day, what, read, value FROM health
            WHERE day BETWEEN ? AND ? AND value IS NOT NULL
            """, first, last
        ) {
            (
                Day(number: $0.int(0)), HealthValue(rawValue: $0.text(1) ?? ""),
                Date(second: $0.int(2)), Data(($0.text(3) ?? "").utf8)
            )
        }
        for (day, value, date, json) in rows {
            health[day, default: Health()].fill(value, from: json, readAt: date)
        }
        let reports = Dictionary(
            uniqueKeysWithValues: try database.rows(
                "SELECT day, reports FROM crash_day WHERE day BETWEEN ? AND ?", first, last
            ) { (Day(number: $0.int(0)), $0.int(1)) })
        return Set(health.keys).union(reports.keys).sorted().map {
            HealthDay(day: $0, health: health[$0] ?? Health(), crashReports: reports[$0])
        }
    }
}

extension Health {
    /// Puts a value of the record in its place. One that cannot be read is left out.
    fileprivate mutating func fill(_ value: HealthValue?, from json: Data, readAt date: Date) {
        func decoded<Value: Codable>() -> Dated<Value>? {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .secondsSince1970
            return (try? decoder.decode(Value.self, from: json)).map { Dated($0, date: date) }
        }
        switch value {
        case .battery: battery = decoded()
        case .drive: drive = decoded()
        case .heat: heat = decoded()
        case .memory: memory = decoded()
        case .crashes: crashes = decoded()
        case .disk: disk = decoded()
        case nil: break
        }
    }
}
