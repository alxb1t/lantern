import Foundation
import LanternPretend
import Testing

@testable import LanternKit

// A record that was written when a load was overloaded sooner than now (plan 10, D9). All on a Mac of 10 cores.

/// Overloaded by the old rule, and not by the limit in force.
private let unbacked = 12.0
/// Overloaded by both.
private let backed = 140.0

/// A row of a minute from this second on, with the stretch that was written to it. Without one, the whole row was.
private func row(_ start: Double, _ load: Double, over: ClosedRange<Double>? = nil) -> Minute {
    let over = over ?? start...(start + 60)
    return Minute(
        start: noticeMorning(start), end: noticeMorning(start + 60), load: load, cores: 10,
        overload: DateInterval(
            start: noticeMorning(over.lowerBound), end: noticeMorning(over.upperBound)))
}

/// A record in a folder of its own with these rows.
private func record(of rows: [Minute]) throws -> TemporaryFolder {
    let folder = try TemporaryFolder()
    let record = try Record(folder: folder.url)
    for row in rows { try record.add(row, Usage()) }
    return folder
}

/// An engine on that record, 30 seconds after the end of its last row.
private func trial(on rows: [Minute], load: Double = 1) async throws -> EngineTrial {
    let time = PretendTime()
    let folder = try record(of: rows)
    time.pass(
        .seconds(rows.map { $0.end.timeIntervalSince(noticeMorning()) }.max() ?? 0) + .seconds(30))
    return try await EngineTrial(in: folder, time: time, load: { _ in load })
}

/// Ten rows by the old rule, and after a pause five that are overloaded by the limit in force.
private let oldAndNew =
    (0..<10).map { row(Double($0) * 60, unbacked) }
    + (0..<5).map { row(1_800 + Double($0) * 60, backed) }

@Test func aRowWhoseLoadIsNotAboveTheLimitHasNoOverloadAndNoPeak() async throws {
    let trial = try await trial(on: oldAndNew)

    let rows = try await trial.minutes()
    #expect(rows.prefix(10).allSatisfy { $0.overload == nil })
    #expect(rows.suffix(5).allSatisfy { $0.overload != nil })
    let peaks = try await trial.engine.peaks(over: .day)
    #expect(peaks.map(\.load) == [backed])
    #expect(peaks.map { trial.seconds(of: $0.stretch) } == [1_800...2_100])
}

/// The peak is all that `‹` and `›` know.
@Test func theButtonsBesideAPeakFindNoneInSuchRows() async throws {
    let trial = try await trial(on: oldAndNew)

    let day = await trial.engine.loadDay
    let chosen = try #require(day.choice(after: .peak(noticeMorning(1_800)), from: nil))
    #expect(!day.has(.previousPeak, from: chosen))
    #expect(!day.has(.nextPeak, from: chosen))
}

@Test func theLevelDoesNotSayOverloadedSinceSuchRows() async throws {
    // Busy by the limits in force, so that the load has a level for which the record is asked since when.
    let busy = 70.0
    let trial = try await trial(on: (0..<10).map { row(Double($0) * 60, busy) }, load: busy)

    await trial.run(for: .seconds(1))

    // Busy, as long as the record says so: from its first row on, and not from this start, 630 seconds after that.
    let now = try #require(await trial.engine.now)
    #expect(now.load.level == .busy)
    #expect(trial.seconds(of: DateInterval(start: now.levelSince, duration: 0)).lowerBound == 0)
}

/// A load of 12 on 10 cores was overloaded once: now it is calm, and the popover says nothing of it.
@Test func thePopoverDoesNotSayOverloadedSinceRowsOfTheOldRule() async throws {
    let trial = try await trial(
        on: (0..<10).map { row(Double($0) * 60, unbacked) }, load: unbacked)

    await trial.run(for: .seconds(1))

    let popover = PopoverContent(await trial.engine.overview, clock: PopoverScene.clock)
    #expect(popover.line == "All quiet.")
    #expect(try await trial.engine.peaks(over: .day) == [])
}

/// The stretch of an overload ends at the first reading below the limit, which stands in the row after.
@Test func theEndOfAnOverloadIsReadFromTheCalmRowAfterIt() async throws {
    let rows = [row(0, backed), row(60, backed), row(120, 2, over: 120...130)]

    let trial = try await trial(on: rows)

    #expect(
        try await trial.engine.peaks(over: .day).map { trial.seconds(of: $0.stretch) } == [0...130])
}

/// Such an end after rows of the old rule is one of theirs.
@Test func theEndOfAnOverloadOfTheOldRuleIsNotRead() async throws {
    let rows = [row(0, unbacked), row(60, unbacked), row(120, 2, over: 120...180)]

    let trial = try await trial(on: rows)

    #expect(try await trial.minutes().allSatisfy { $0.overload == nil })
}

/// The notification of the old rule may still stand in the Notification Centre: its click finds no peak.
@Test func aClickOnANotificationOfTheOldRuleChoosesNoPeak() async throws {
    let trial = try await trial(on: (0..<10).map { row(Double($0) * 60, unbacked) })
    let day = await trial.engine.loadDay
    let asked = LoadChoice(
        stretch: DateInterval(start: noticeMorning(), end: noticeMorning(600)), isPeak: true)

    let choice = try #require(day.kept(asked))

    let content = LoadContent(day, nil, clock: PopoverScene.clock, choice: choice)
    let selection = try #require(content.selection)
    #expect(!choice.isPeak)
    #expect(!selection.isOverloaded)
    #expect(!selection.title.hasPrefix("Peak"))
}

/// The end of an overload is read after a row that was overloaded to its end. After one whose overload ended within
/// it, what a row of the old rule says is not read.
@Test func theEndAfterAnOverloadThatHadEndedIsNotRead() async throws {
    let rows = [row(0, backed, over: 0...58), row(60, unbacked, over: 60...90)]

    let trial = try await trial(on: rows)

    #expect(try await trial.minutes().map { $0.overload != nil } == [true, false])
}

/// Nor is a stretch that begins within its row the end of the one before.
@Test func aStretchThatBeginsWithinItsRowEndsNoneBeforeIt() async throws {
    let rows = [row(0, backed), row(60, unbacked, over: 63...90)]

    let trial = try await trial(on: rows)

    #expect(try await trial.minutes().map { $0.overload != nil } == [true, false])
}
