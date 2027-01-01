import Foundation
import SQLite3

/// A value of a row, on its way into the database.
enum SQLValue: Equatable {
    case int(Int)
    case real(Double)
    case text(String)
    case null
}

/// What SQLite refused, in its own words.
struct SQLError: Error, CustomStringConvertible {
    let code: Int32
    let description: String

    /// Somebody else has the file.
    var isBusy: Bool { code & 0xff == SQLITE_BUSY }
}

/// One SQLite file, kept open. Each statement is prepared once, and used again.
final class Database {
    /// Nothing once it is closed: SQLite then answers each statement with an error.
    private var handle: OpaquePointer?
    private var statements: [String: Statement] = [:]

    /// Opens a file that is there. A statement that finds it locked tries again for so long before it gives up.
    init(file: URL, waitingForALock: Duration = .zero) throws {
        var handle: OpaquePointer?
        let code = sqlite3_open_v2(
            file.path(percentEncoded: false), &handle, SQLITE_OPEN_READWRITE, nil)
        guard code == SQLITE_OK, let handle else {
            let words = String(cString: sqlite3_errstr(code))
            sqlite3_close(handle)
            throw SQLError(code: code, description: words)
        }
        self.handle = handle
        // Before the first statement, which may be the one that meets a lock.
        sqlite3_busy_timeout(handle, Int32(waitingForALock / .milliseconds(1)))
    }

    deinit { close() }

    /// Lets go of the file, and of its locks.
    func close() {
        for statement in statements.values { sqlite3_finalize(statement.handle) }
        statements = [:]
        sqlite3_close(handle)
        handle = nil
    }

    /// How many statements are kept prepared: one for each text that was run.
    var preparedStatements: Int { statements.count }

    /// How often one was run. A test counts by it what asks the file for anything.
    private(set) var statementsRun = 0

    /// How many rows they gave. A test counts by it how much of the file was read.
    private(set) var rowsRead = 0

    func run(_ sql: String, _ values: SQLValue...) throws {
        _ = try rows(sql, values) { _ in }
    }

    /// Each row that comes of this, read by `read`.
    func rows<Row>(_ sql: String, _ values: SQLValue..., read: (Statement) -> Row) throws -> [Row] {
        try rows(sql, values, read: read)
    }

    /// Does all of it, or nothing.
    func transaction(_ body: () throws -> Void) throws {
        try run("BEGIN IMMEDIATE")
        do {
            try body()
            try run("COMMIT")
        } catch {
            // SQLite may have taken it all back by itself. Then this finds nothing to do, and the first error counts.
            try? run("ROLLBACK")
            throw error
        }
    }

    private func rows<Row>(_ sql: String, _ values: [SQLValue], read: (Statement) -> Row) throws
        -> [Row]
    {
        let statement = try statement(sql)
        statementsRun += 1
        defer {
            sqlite3_reset(statement.handle)
            sqlite3_clear_bindings(statement.handle)
        }
        for (place, value) in values.enumerated() {
            try check(statement.bind(value, at: Int32(place + 1)))
        }
        var rows: [Row] = []
        while true {
            let code = sqlite3_step(statement.handle)
            if code == SQLITE_DONE { return rows }
            guard code == SQLITE_ROW else { throw error(code) }
            rows.append(read(statement))
            rowsRead += 1
        }
    }

    private func statement(_ sql: String) throws -> Statement {
        if let known = statements[sql] { return known }
        var handle: OpaquePointer?
        try check(
            sqlite3_prepare_v3(
                self.handle, sql, -1, UInt32(SQLITE_PREPARE_PERSISTENT), &handle, nil))
        // There is none for a text without a statement, which is a slip of who wrote it.
        guard let handle else {
            throw SQLError(code: SQLITE_MISUSE, description: "no statement: \(sql)")
        }
        let statement = Statement(handle: handle)
        statements[sql] = statement
        return statement
    }

    private func check(_ code: Int32) throws {
        if code != SQLITE_OK { throw error(code) }
    }

    private func error(_ code: Int32) -> SQLError {
        SQLError(code: code, description: String(cString: sqlite3_errmsg(handle)))
    }
}

/// A prepared statement. While it runs it stands on a row, whose columns it gives, counted from 0.
struct Statement {
    fileprivate let handle: OpaquePointer

    func int(_ column: Int32) -> Int { Int(sqlite3_column_int64(handle, column)) }

    func real(_ column: Int32) -> Double { sqlite3_column_double(handle, column) }

    func isNull(_ column: Int32) -> Bool { sqlite3_column_type(handle, column) == SQLITE_NULL }

    /// Nothing for a column that is null.
    func text(_ column: Int32) -> String? {
        sqlite3_column_text(handle, column).map { String(cString: $0) }
    }

    fileprivate func bind(_ value: SQLValue, at place: Int32) -> Int32 {
        switch value {
        case .int(let number): sqlite3_bind_int64(handle, place, Int64(number))
        case .real(let number): sqlite3_bind_double(handle, place, number)
        case .null: sqlite3_bind_null(handle, place)
        case .text(let text):
            // SQLite takes a copy: Swift lets go of the text after the call. This is its SQLITE_TRANSIENT.
            sqlite3_bind_text(
                handle, place, text, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        }
    }
}
