import Foundation

/// When each notification was sent, so that a new start of the app does not send it again.
extension Record {
    /// Version 5. `what` is the name of a `HealthWarning`, or that of the overload, and `sent` is whole seconds since 1970.
    static let noticeTables = [
        "CREATE TABLE notice (what TEXT PRIMARY KEY, sent INTEGER NOT NULL) WITHOUT ROWID"
    ]

    func keepNotice(_ what: String, sent date: Date) throws {
        try database.run(
            "INSERT OR REPLACE INTO notice VALUES (?, ?)", .text(what), .int(date.second))
    }

    func forgetNotice(_ what: String) throws {
        try database.run("DELETE FROM notice WHERE what = ?", .text(what))
    }

    func notices() throws -> [String: Date] {
        let rows = try database.rows("SELECT what, sent FROM notice") {
            ($0.text(0) ?? "", Date(second: $0.int(1)))
        }
        return Dictionary(rows, uniquingKeysWith: max)
    }
}
