import Foundation
import LanternPretend
import Testing

@testable import LanternKit

private typealias Program = (name: String, app: String, seconds: Double, kilobytes: Int)

extension Engine {
    /// A row of one minute that ends so many seconds before this moment, with these programs.
    fileprivate func keep(_ end: Date, before: Double, _ programs: [Program]) throws {
        var usage = Usage(over: .seconds(60))
        for program in programs {
            usage.add(
                program.name, app: program.app, cpuTime: .seconds(program.seconds),
                residentBytes: program.kilobytes * 1_024)
        }
        try record.add(
            Minute(start: end - before - 60, end: end - before, load: 2, cores: 10), usage)
    }
}

extension Engine {
    fileprivate var preparedStatements: Int { record.database.preparedStatements }
}

/// An engine on a pretend Mac, and the last whole minute of its time.
private func trial() async throws -> (EngineTrial, Date) {
    let trial = try await EngineTrial()
    let now = trial.time.now.date.timeIntervalSince1970
    return (trial, Date(timeIntervalSince1970: (now / 60).rounded(.down) * 60))
}

private let loom: Program = ("loom", "Loom", 30, 2_048)

@Test func aWeekGivesEachProcessItsCPUTimeByStretchOfEightHours() async throws {
    let (trial, end) = try await trial()
    // In the last stretch of eight hours, in the one before, and in the first.
    try await trial.engine.keep(end, before: 0, [loom])
    try await trial.engine.keep(end, before: 60, [loom])
    try await trial.engine.keep(end, before: 9 * 3_600, [("loom", "Loom", 12, 4_096)])
    try await trial.engine.keep(end, before: 7 * 86_400 - 120, [("weft", "Loom", 90, 1_024)])
    // Older than the week.
    try await trial.engine.keep(end, before: 7 * 86_400 + 60, [("warp", "Loom", 500, 1_024)])

    let week = await trial.engine.hogs(over: .week)
    #expect(week.period == .week)
    #expect(week.end == end)
    #expect(week.processes.map(\.name) == ["weft", "loom"])
    #expect(week.processes.map(\.cpuTime) == [.seconds(90), .seconds(72)])
    let woven = try #require(week.processes.last)
    #expect(woven.byStretch.count == 21)
    #expect(woven.byStretch[20] == .seconds(60))
    #expect(woven.byStretch[19] == .seconds(12))
    #expect(woven.byStretch.reduce(.zero, +) == woven.cpuTime)
    #expect(woven.app == "Loom")
    #expect(woven.residentBytes == 4_096 * 1_024)
    #expect(week.processes.first?.byStretch.first == .seconds(90))
    #expect(week.hasRows.indices.filter { week.hasRows[$0] } == [0, 19, 20])
}

/// Hogs asks again each minute, for as long as it is open.
@Test func theQuestionForOneMinuteAfterAnotherPreparesNothingMore() async throws {
    let (trial, end) = try await trial()
    try await trial.engine.keep(end, before: 0, [loom])
    _ = await trial.engine.hogs(over: .day)
    let first = await trial.engine.preparedStatements

    for _ in 1..<60 {
        trial.time.pass(.seconds(60))
        _ = await trial.engine.hogs(over: .day)
    }

    #expect(await trial.engine.preparedStatements == first)
    let day = await trial.engine.hogs(over: .day)
    #expect(day.end == end + 59 * 60)
    #expect(day.processes.map(\.cpuTime) == [.seconds(30)])
}

@Test func aDayHasTwentyFourStretchesOfAnHour() async throws {
    let (trial, end) = try await trial()
    try await trial.engine.keep(end, before: 0, [loom])
    try await trial.engine.keep(end, before: 3_600, [loom])
    try await trial.engine.keep(end, before: 86_400, [loom])

    let day = await trial.engine.hogs(over: .day)
    #expect(day.processes.first?.cpuTime == .seconds(60))
    #expect(day.processes.first?.byStretch.count == 24)
    #expect(day.hasRows.indices.filter { day.hasRows[$0] } == [22, 23])
    #expect(day.historyBegan == end - 86_400 - 60)
}

/// The row that is newer than the last whole minute counts to the last stretch.
@Test func theRowAfterTheLastWholeMinuteCountsToTheLastStretch() async throws {
    let (trial, end) = try await trial()
    try await trial.engine.keep(end, before: -30, [loom])

    let day = await trial.engine.hogs(over: .day)
    #expect(day.processes.first?.byStretch.last == .seconds(30))
}

@Test func twelveProcessesAreGivenAtMostTheMostCPUTimeFirst() async throws {
    let (trial, end) = try await trial()
    let programs = (1...15).map { ("loom-\($0)", "Loom", Double($0), 1_024) }
    try await trial.engine.keep(end, before: 0, programs)

    let day = await trial.engine.hogs(over: .day)
    #expect(day.processes.map(\.name) == (4...15).reversed().map { "loom-\($0)" })
}

@Test func aRecordWithoutARowGivesNoProcessAndNoHistory() async throws {
    let (trial, _) = try await trial()

    let day = await trial.engine.hogs(over: .day)
    #expect(day.processes.isEmpty)
    #expect(day.historyBegan == nil)
    #expect(day.hasRows == Array(repeating: false, count: 24))
}
