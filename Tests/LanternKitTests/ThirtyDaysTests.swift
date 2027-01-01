import Foundation
import LanternPretend
import Testing

@testable import LanternKit

private let day = 86_400.0

/// A trial on battery, for its fewer rows, whose Mac sleeps from the third to the fourth hour. What runs has the number
/// of the day in its name.
private func trial(
    in folder: TemporaryFolder? = nil, time: PretendTime = PretendTime()
) async throws -> EngineTrial {
    try await EngineTrial(
        in: folder, time: time, onMains: { _ in false },
        processes: { time in
            let day = Int(time / .seconds(day))
            return (0..<30).map {
                PretendProgram(
                    id: Int32($0 + 20), path: "/opt/acme/bin/loom-\(day)-\($0)", cores: 0.1)
            }.running(at: time)
        })
}

@Test func theRowsAreKeptForThirtyDays() async throws {
    let trial = try await trial(time: PretendTime(asleep: [.seconds(10_810) ..< .seconds(14_400)]))
    await trial.run(for: .seconds(day))
    #expect(try await trial.minutes().count == 276)

    // Half of the first day is thirty days old when a day more is over.
    trial.time.pass(.seconds(28.5 * day))
    await trial.run(for: .seconds(day + 301))

    let now = trial.time.now.date
    let minutes = try await trial.minutes()
    let first = try #require(minutes.first)
    #expect(first.end >= now - 30 * day - 1)
    #expect(first.end <= now - 30 * day + 600)
    let beginning = try await trial.engine.historyBegan()
    #expect(beginning == minutes.first?.start)
    // The sleep of that day is gone with its rows.
    let asleep = DateInterval(start: now - 30.5 * day + 11_000, duration: 60)
    #expect(try await trial.engine.silence(in: asleep) == .noRecord)
}

/// The old rows go once a day, and no other time: that is a write of its own. The Mac is off for the most of each day.
@Test func overAMonthNoRowIsOlderThanADayMore() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    for number in 0..<40 {
        let trial = try await trial(in: folder, time: time)
        await trial.run(for: .seconds(7_200))
        let now = time.now.date
        let began = try #require(try await trial.engine.historyBegan())
        #expect(began > now - 31 * day - 7_200)
        // No row goes before its time: an hour has twelve.
        let lastDays = DateInterval(start: now - 30 * day, end: now)
        #expect(try await trial.engine.minutes(in: lastDays).count == 24 * min(number + 1, 30))
        time.pass(.seconds(day - 7_200))
    }
}

/// Somebody sets the date far off, for a trial of something else, and sets it right again. By the date alone, all rows
/// would be too old in between.
@Test(arguments: [60.0, -60])
func aDateThatIsSetFarOffForAWhileTakesNoRowAway(days: Double) async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    /// Lantern starts, and is at work for an hour. Gives all rows of the record.
    func anHour() async throws -> [Minute] {
        let trial = try await trial(in: folder, time: time)
        await trial.run(for: .seconds(3_600))
        return try await trial.minutes()
    }
    let rows = try await anHour()
    #expect(rows.count == 12)

    time.setClock(by: days * day)
    for _ in 0..<2 { _ = try await anHour() }
    time.setClock(by: -days * day)
    #expect(try await anHour().contains(rows))

    // Nor on the next day.
    time.pass(.seconds(day))
    #expect(try await anHour().contains(rows))
}

/// When the engine was not at work for long, nobody can say whether the date is right. What is too old goes a day
/// later.
@Test func afterAMonthAwayTheOldRowsGoWithTheNextDay() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    let start = time.now.date
    do {
        let trial = try await trial(in: folder, time: time)
        await trial.run(for: .seconds(day / 2))
    }
    time.pass(.seconds(60 * day))

    // Lantern starts anew with the Mac.
    for hours in [1.0, 22, 2] {
        let trial = try await trial(in: folder, time: time)
        await trial.run(for: .seconds(hours * 3_600))
    }

    try await folder.engineIsGone()
    let began = try #require(try Record(folder: folder.url).firstMinute()).start
    #expect(began == start + 60.5 * day)
}

/// The room of what is gone is used again, also that of names that nothing has any more.
@Test func afterThirtyDaysTheFileGrowsNoMore() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    let file = folder.url.appending(path: "lantern.db")
    var sizes: [Int] = []
    for _ in 0..<6 {
        do {
            let trial = try await trial(in: folder, time: time)
            await trial.run(for: .seconds(day))
        }
        try await folder.engineIsGone()
        sizes.append(try Data(contentsOf: file).count)
        time.pass(.seconds(31 * day))
    }

    // The rows of a time go when the one after the next begins: for the days between nobody can say that they were.
    #expect(sizes[0] > 100_000)
    #expect(try #require(sizes.max()) <= sizes[1] + 32_768)
    let database = try Database(file: file)
    #expect(try database.rows("SELECT count(*) FROM minute") { $0.int(0) } == [2 * 288])
    #expect(try database.rows("SELECT count(*) FROM name") { $0.int(0) } == [2 * 30])
}

/// What the engine was doing may hold it for a moment after its test has let go of it. Here it is held on purpose.
@Test func theNextEngineIsOpenedOnceTheOneBeforeItIsGone() async throws {
    let folder = try TemporaryFolder()
    do {
        let first = try await trial(in: folder)
        let engine = first.engine
        Task {
            try? await Task.sleep(for: .milliseconds(200))
            withExtendedLifetime(engine) {}
        }
    }
    _ = try await trial(in: folder)
}

@Test func theHistoryBeganWithItsFirstRow() async throws {
    let trial = try await trial()
    #expect(try await trial.engine.historyBegan() == nil)
    let start = trial.time.now.date

    await trial.run(for: .seconds(900))

    #expect(try await trial.engine.historyBegan() == start)
    // `CPU, 15 min`.
    #expect(try await trial.engine.cpuTime(over: .day).first?.over == .seconds(900))
}

/// SQLite says the same of a file that may not grow as of a disk that is full. It is let grow no further here.
@Test(.timeLimit(.minutes(2))) func aRowThatCannotBeWrittenIsToldAndTheEngineGoesOn() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    let rows: [Minute]
    do {
        let trial = try await EngineTrial(
            in: folder, time: time, processes: { manyNames(at: $0) }, mostPages: 20)
        await trial.run(for: .seconds(3_600))
        rows = try await trial.minutes()
        #expect((1..<60).contains(rows.count))

        let told = await trial.told(in: .seconds(60))
        #expect(told.contains(.notRecorded("database or disk is full")))
        #expect(told.contains(.load))
        #expect(await trial.engine.now != nil)
        #expect(try await trial.minutes() == rows)
    }

    // With room again it goes on, and what was there is whole.
    let next = try await EngineTrial(in: folder, time: time)
    await next.run(for: .seconds(60))
    #expect(try await next.minutes().dropLast() == rows[...])
}
