import Foundation

/// The history of the services: the changes of their states, each with the time it began.
extension Record {
    /// `state` is the number of a `ServiceState`, and nothing for a service that is gone.
    static let serviceTables = [
        """
        CREATE TABLE service (
            id INTEGER PRIMARY KEY, domain TEXT NOT NULL, label TEXT NOT NULL, UNIQUE (domain, label))
        """,
        """
        CREATE TABLE service_state (
            service INTEGER NOT NULL, starts INTEGER NOT NULL, state INTEGER,
            PRIMARY KEY (service, starts)) WITHOUT ROWID
        """,
    ]

    /// Version 2: the counts of each service that is not Apple's. `reported` and `ended` are what macOS said when they
    /// were last taken. Of the last run: `code` or `signal` says how it ended, and neither while it goes on; signal 0
    /// is a run that has not ended.
    static let countTables = [
        """
        CREATE TABLE service_count (
            service INTEGER PRIMARY KEY, runs INTEGER NOT NULL, seen INTEGER NOT NULL,
            failed INTEGER NOT NULL, first_seen INTEGER NOT NULL, reported INTEGER NOT NULL,
            ended INTEGER NOT NULL, last_run INTEGER, code INTEGER, signal INTEGER)
        """
    ]

    /// Adds the changes and the counts of one reading: all of them, or none. The counts of a service come with its
    /// first change or after it.
    func add(
        _ changes: some Collection<ServiceChange>,
        tallies: some Collection<(key: ServiceID, value: ServiceTally)> = [
            ServiceID: ServiceTally
        ]()
    ) throws {
        guard !changes.isEmpty || !tallies.isEmpty else { return }
        try database.transaction {
            for change in changes {
                let domain = SQLValue.text(change.id.domain.target)
                let label = SQLValue.text(change.id.label)
                try database.run(
                    "INSERT OR IGNORE INTO service (domain, label) VALUES (?, ?)", domain, label)
                // Somebody who sets the clock back lives through a time twice: the later one counts.
                try database.run(
                    """
                    DELETE FROM service_state WHERE starts >= ?
                        AND service = (SELECT id FROM service WHERE domain = ? AND label = ?)
                    """, .int(change.since.second), domain, label)
                try database.run(
                    """
                    INSERT INTO service_state
                    SELECT id, ?, ? FROM service WHERE domain = ? AND label = ?
                    """, .int(change.since.second), change.state.map { .int($0.rawValue) } ?? .null,
                    domain, label)
            }
            for (id, tally) in tallies { try write(tally, of: id) }
        }
    }

    private func write(_ tally: ServiceTally, of id: ServiceID) throws {
        let counts = tally.counts
        var code = SQLValue.null
        var signal = SQLValue.null
        switch counts.lastRun?.result {
        case .code(let number): code = .int(Int(number))
        case .signal(let number): signal = .int(Int(number))
        case .never: signal = .int(0)
        case nil: break
        }
        try database.run(
            """
            INSERT OR REPLACE INTO service_count
            SELECT id, ?, ?, ?, ?, ?, ?, ?, ?, ? FROM service WHERE domain = ? AND label = ?
            """, .int(counts.runs), .int(counts.seenRuns), .int(counts.failedRuns),
            .int(counts.firstSeen.second), .int(tally.reported), .int(tally.reportedEnded),
            counts.lastRun.map { .int($0.at.second) } ?? .null, code, signal,
            .text(id.domain.target), .text(id.label))
    }

    /// The counts of each service.
    func tallies() throws -> [ServiceID: ServiceTally] {
        let rows = try database.rows(
            """
            SELECT domain, label, runs, seen, failed, first_seen, reported, ended, last_run, code, signal
            FROM service_count JOIN service ON service.id = service
            """
        ) { row -> (ServiceID, ServiceTally)? in
            // Without a day from which it counts there are no counts: the next print begins them anew.
            guard let domain = row.text(0).flatMap(ServiceDomain.init(target:)),
                let label = row.text(1), let firstSeen = Date(possibleSecond: row.int(5))
            else { return nil }
            let lastRunAt = row.isNull(8) ? nil : Date(possibleSecond: row.int(8))
            // An exit code or a signal that is no number of 32 bits says nothing of a run: then there is none.
            var result: LastExit?
            var isPossible = true
            if !row.isNull(9) {
                result = Int32(exactly: row.int(9)).map(LastExit.code)
                isPossible = result != nil
            } else if !row.isNull(10) {
                result =
                    row.int(10) == 0 ? .never : Int32(exactly: row.int(10)).map(LastExit.signal)
                isPossible = result != nil
            }
            let counts = ServiceCounts(
                runs: row.int(2), seenRuns: row.int(3), failedRuns: row.int(4),
                firstSeen: firstSeen,
                lastRun: isPossible ? lastRunAt.map { ServiceRun(at: $0, result: result) } : nil)
            return (
                ServiceID(label: label, domain: domain),
                ServiceTally(counts: counts, reported: row.int(6), reportedEnded: row.int(7))
            )
        }
        return Dictionary(rows.compactMap(\.self)) { $1 }
    }

    /// The newest change of each service.
    func newestChanges() throws -> [ServiceChange] {
        // With one MAX in it, SQLite takes the other columns from the row that has it.
        try database.rows(
            """
            SELECT domain, label, state, MAX(starts) FROM service_state
            JOIN service ON service.id = service GROUP BY service
            """
        ) { row -> ServiceChange? in
            guard let domain = row.text(0).flatMap(ServiceDomain.init(target:)),
                let label = row.text(1)
            else { return nil }
            return ServiceChange(
                id: ServiceID(label: label, domain: domain),
                state: row.isNull(2) ? nil : ServiceState(rawValue: row.int(2)),
                since: Date(second: row.int(3)))
        }.compactMap(\.self)
    }

    /// Deletes the changes before this but the newest of each service, which says what it does since then. Of one that
    /// is gone nothing is left. It is a part of `deleteRows`.
    func deleteChanges(before end: SQLValue) throws {
        try database.run(
            """
            DELETE FROM service_state WHERE starts < ? AND (state IS NULL OR starts < (
                SELECT MAX(starts) FROM service_state AS newest
                WHERE newest.service = service_state.service))
            """, end)
        try database.run(
            "DELETE FROM service WHERE id NOT IN (SELECT service FROM service_state)")
        try database.run("DELETE FROM service_count WHERE service NOT IN (SELECT id FROM service)")
    }
}

extension Date {
    /// A time that a record can hold: nothing before 1970, and nothing after the year 4000. A number far beyond
    /// that is a damaged one, and would trap on its way back into the record.
    fileprivate init?(possibleSecond second: Int) {
        guard second >= 0, second <= Int(Date.distantFuture.timeIntervalSince1970) else {
            return nil
        }
        self.init(second: second)
    }
}
