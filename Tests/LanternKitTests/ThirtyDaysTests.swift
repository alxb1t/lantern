import Foundation
import LanternPretend
import Testing

@testable import LanternKit

private let day = 86_400.0

/// A trial on battery, for its fewer rows, whose Mac sleeps from the third to the fourth hour. What runs has the number
/// of the day in its name.
private func trial(
    in folder: TemporaryFolder? = nil, time: PretendTime = PretendTime()
) throws -> EngineTrial {
    try EngineTrial(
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
    let trial = try trial(time: PretendTime(asleep: [.seconds(10_810) ..< .seconds(14_400)]))
    await trial.run(for: .seconds(day))
    #expect(try await trial.minutes().count == 276)

    // Half of the first day is then thirty days old.
    trial.time.pass(.seconds(29.5 * day))
    await trial.run(for: .seconds(301))

    let now = trial.time.now.date
    let minutes = try await trial.minutes()
    #expect(minutes.count == 145)
    #expect(try #require(minutes.first).end >= now - 30 * day - 1)
    let beginning = try await trial.engine.historyBegan()
    #expect(beginning == minutes.first?.start)
    // The sleep of that day is gone with its rows.
    let asleep = DateInterval(start: now - 30.5 * day + 11_000, duration: 60)
    #expect(try await trial.engine.silence(in: asleep) == .noRecord)
}

/// The old rows go once a day, and no other time: that is a write of its own.
@Test func overAMonthNoRowIsOlderThanADayMore() async throws {
    let trial = try trial()
    for _ in 0..<3 {
        await trial.run(for: .seconds(day))
        trial.time.pass(.seconds(9.7 * day))
    }
    for _ in 0..<8 {
        await trial.run(for: .seconds(day / 4))
        let now = trial.time.now.date
        let began = try #require(try await trial.engine.historyBegan())
        #expect(began > now - 31 * day - 600)
    }
    // All of the second day is still there.
    let second = trial.time.now.date - (2 + 9.7 + 1 + 9.7 + 1) * day
    let rows = try await trial.engine.minutes(in: DateInterval(start: second, duration: day))
    #expect(rows.count >= 288)
}

/// The room of what is gone is used again, also that of names that nothing has any more.
@Test func afterThirtyDaysTheFileGrowsNoMore() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    let file = folder.url.appending(path: "lantern.db")
    var sizes: [Int] = []
    for _ in 0..<6 {
        do {
            let trial = try trial(in: folder, time: time)
            await trial.run(for: .seconds(day))
            #expect(try await trial.minutes().count == 288)
        }
        sizes.append(try Data(contentsOf: file).count)
        time.pass(.seconds(31 * day))
    }

    #expect(sizes[0] > 100_000)
    #expect(try #require(sizes.max()) <= sizes[0] + 8_192)
    let names = try Database(file: file).rows("SELECT count(*) FROM name") { $0.int(0) }
    // Those of the last time. Its last reading is on the next day.
    #expect(names == [30])
}

@Test func theHistoryBeganWithItsFirstRow() async throws {
    let trial = try trial()
    #expect(try await trial.engine.historyBegan() == nil)
    let start = trial.time.now.date

    await trial.run(for: .seconds(900))

    #expect(try await trial.engine.historyBegan() == start)
    // `CPU, 15 min`.
    #expect(try await trial.engine.cpuTime(over: .day).first?.over == .seconds(900))
}

/// SQLite says the same of a file that may not grow as of a disk that is full. It is let grow no further here.
@Test func aRowThatCannotBeWrittenIsToldAndTheEngineGoesOn() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    let rows: [Minute]
    do {
        var mac = Mac.pretend()
        mac.processes = PretendReader {
            (0..<15).map {
                let name = "loom-\(time.now.elapsed / .seconds(60))-\($0)"
                return PretendProgram(id: Int32($0 + 20), path: "/opt/acme/bin/\(name)", cores: 0.1)
            }.running(at: time.now.elapsed)
        }
        let engine = try Engine(
            mac: mac, folder: folder.url, time: time, patience: .seconds(60), mostPages: 20)
        time.give(.seconds(3_600))
        await engine.run()
        rows = try await engine.minutes(over: .day)
        #expect((1..<60).contains(rows.count))

        let changes = await engine.changes()
        time.give(.seconds(60))
        await engine.run()
        let listener = Task { await changes.reduce(into: []) { $0.append($1) } }
        listener.cancel()
        let told = await listener.value
        #expect(told.contains(.notRecorded("database or disk is full")))
        #expect(told.contains(.load))
        #expect(await engine.now != nil)
        #expect(try await engine.minutes(over: .day) == rows)
    }

    // With room again it goes on, and what was there is whole.
    let next = try EngineTrial(in: folder, time: time)
    await next.run(for: .seconds(60))
    #expect(try await next.minutes().dropLast() == rows[...])
}
