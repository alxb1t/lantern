import Foundation
import Testing

@testable import LanternKit

// The record forgets the names of the programs after 30 days, also that of one that crashed (plan 11, D10).

/// So many days before the morning of the pretend time.
private func daysAgo(_ days: Int) -> Date { noticeMorning(Double(-days) * 86_400) }

/// A record in this folder with a year of crashes: on each day one report, of which it keeps the count and the program.
/// The test holds the folder as long as it has the record: macOS refuses a file that is gone.
private func yearOfCrashes(in folder: TemporaryFolder) throws -> Record {
    let record = try Record(folder: folder.url)
    for days in 0..<365 {
        let report = CrashReport(process: "loom-\(days)", date: daysAgo(days), origin: .user)
        let day = Day(daysAgo(days), in: .gmt)
        try record.keep(
            Dated(CrashCount(count: 1, newest: report), date: daysAgo(days)), as: .crashes, on: day)
        try record.keepCrashReports([(day, 1)])
    }
    return record
}

private func year(of record: Record) throws -> [HealthDay] {
    try record.health(from: Day(daysAgo(364), in: .gmt), to: Day(daysAgo(0), in: .gmt))
}

@Test func aCrashOfMoreThan30DaysAgoHasItsCountAndNoName() throws {
    let folder = try TemporaryFolder()
    let record = try yearOfCrashes(in: folder)
    defer { withExtendedLifetime(folder) {} }
    let before = try year(of: record)

    try record.clean(at: daysAgo(0))

    let after = try year(of: record)
    #expect(after.map(\.crashReports) == before.map(\.crashReports))
    #expect(after.map { $0.health.crashes?.value.count } == Array(repeating: 1, count: 365))
    #expect(after.map { $0.health.crashes?.date } == before.map { $0.health.crashes?.date })
    // The oldest first: those of the last 30 days keep their names.
    let names = after.map { $0.health.crashes?.value.newest?.process }
    #expect(names.prefix(334) == Array(repeating: nil, count: 334)[...])
    #expect(names.suffix(31) == (0...30).reversed().map { "loom-\($0)" }[...])
}

/// A day whose value cannot be read is left as it is, and the clean goes on.
@Test func aDamagedDayOfCrashesDoesNotStopTheClean() throws {
    let folder = try TemporaryFolder()
    let record = try yearOfCrashes(in: folder)
    defer { withExtendedLifetime(folder) {} }
    try record.database.run(
        "UPDATE health SET value = 'no JSON' WHERE day = ?",
        .int(Day(daysAgo(100), in: .gmt).number))

    try record.clean(at: daysAgo(0))

    let days = try year(of: record)
    #expect(days.first?.health.crashes?.value == CrashCount(count: 1, newest: nil))
}

/// What is deleted is overwritten, so that it cannot be read in the file's free pages.
@Test func whatTheRecordDeletesIsOverwritten() throws {
    let folder = try TemporaryFolder()
    let record = try Record(folder: folder.url)

    #expect(try record.database.rows("PRAGMA secure_delete") { $0.int(0) } == [1])
}
