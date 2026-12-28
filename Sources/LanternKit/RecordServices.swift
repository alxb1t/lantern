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

    /// Adds the changes of one reading: all of them, or none.
    func add(_ changes: some Collection<ServiceChange>) throws {
        guard !changes.isEmpty else { return }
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
        }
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
    }
}
