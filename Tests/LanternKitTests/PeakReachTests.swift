import Foundation
import LanternPretend
import Testing

@testable import LanternKit

// How far back the record is read for the peaks of a stretch (plan 12, R3-5). All on a Mac of 10 cores.

private let minute = 60.0
private let day = 86_400.0

/// The end of the records here: 30 days after they begin.
private let now = 30 * day

/// A row from this second to that one, both after the record begins.
private func row(
    _ start: Double, _ end: Double, load: Double = 190, over: ClosedRange<Double>? = nil
) -> Minute {
    Minute(
        start: noticeMorning(start), end: noticeMorning(end), load: load, cores: 10,
        overload: over.map {
            DateInterval(start: noticeMorning($0.lowerBound), end: noticeMorning($0.upperBound))
        })
}

/// A record in a folder of its own with these rows.
private func folder(with rows: [Minute]) throws -> TemporaryFolder {
    let folder = try TemporaryFolder()
    let record = try Record(folder: folder.url)
    for row in rows { try record.add(row, Usage()) }
    return folder
}

/// Every ten minutes of the 30 days a row that is overloaded: each is a peak of its own.
private let everyTenMinutes = (0..<4_320).map {
    row(Double($0) * 600, Double($0) * 600 + minute)
}

@Test func thePeaksOfTheLastDayAreReadWithoutARowOfTheDaysBefore() throws {
    let folder = try folder(with: everyTenMinutes)
    let record = try Record(folder: folder.url)

    let read = try record.overloadedMinutes(
        from: noticeMorning(now - day), until: noticeMorning(now))

    #expect(read.count == 144)
    #expect(read.allSatisfy { $0.end >= noticeMorning(now - day) })
}

/// The table is not walked through: SQLite finds the first row by its key, the end of a row.
@Test func theRowsOfThePeaksAreSearchedByTheKeyOfTheRows() throws {
    let folder = try folder(with: [])
    let record = try Record(folder: folder.url)

    let plan = try record.database.rows(
        "EXPLAIN QUERY PLAN \(Record.selectOverloaded)", .int(0), .int(1)
    ) { $0.text(3) ?? "" }

    #expect(plan.contains("SEARCH minute USING INTEGER PRIMARY KEY (rowid>? AND rowid<?)"))
    #expect(!plan.contains { $0.hasPrefix("SCAN") })
}

// MARK: Against the whole record

/// Numbers that look thrown by dice, and are the same at each run.
private struct Dice {
    private var state: UInt64 = 42

    /// From 0 to one below `sides`.
    mutating func roll(_ sides: Int) -> Int {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Int((state >> 33) % UInt64(sides))
    }
}

/// 30 days with peaks of many shapes: rows of a minute and of five, dips and pauses shorter and longer than ends a peak,
/// overloads that fill a row or a part of it, rows of no length, rows of the old rule that are not overloaded by the
/// limit in force, one peak that lasts from two days before the last day into it, and one that goes on now.
private let shapes: [Minute] = {
    var dice = Dice()
    var rows: [Minute] = []
    var time = 0.0
    func add(_ length: Double, load: Double, over: ClosedRange<Double>? = nil) {
        rows.append(row(time, time + length, load: load, over: over))
        time += length
    }
    while time < now - 3_600 {
        // One that lasts without a break from three days before the end to half a day before it.
        if time >= now - 3 * day, time < now - 3 * day + 3_600 {
            while time < now - day / 2 { add(minute, load: 150) }
        }
        let length = [minute, minute, minute, 5 * minute][dice.roll(4)]
        switch dice.roll(10) {
        case 0, 1: add(length, load: 190)
        case 2: add(length, load: 190, over: (time + length / 2)...(time + length))
        // The load was below the limit at the end of the row.
        case 3: add(length, load: 2, over: time...(time + 20))
        // By the old rule alone.
        case 4: for _ in 0...dice.roll(30) { add(minute, load: 12, over: time...(time + minute)) }
        case 5: add(length, load: 2)
        // A pause: the Mac slept, or nobody read.
        case 6: time += Double(dice.roll(12)) * minute
        case 7: time += Double(1 + dice.roll(180)) * minute
        case 8:
            time += 10 * minute
            add(0, load: 190)
        default: for _ in 0...dice.roll(8) { add(minute, load: 2) }
        }
    }
    while time < now { add(minute, load: 190) }
    return rows
}()

/// The peaks are what all the rows of the record give.
@Test func thePeaksOfAStretchAreThoseThatTheWholeRecordGives() async throws {
    let folder = try folder(with: shapes)
    let time = PretendTime()
    let end = shapes.last!.end.timeIntervalSince(noticeMorning())
    time.pass(.seconds(end) + .seconds(30))
    let trial = try await EngineTrial(in: folder, time: time)

    let all = Peak.peaks(in: try await trial.minutes(), seenAt: time.now.date)
    let dayStart = time.now.date - day
    // The shapes have the two that matter most: one from days before into the last day, and one that goes on.
    #expect(
        all.contains {
            $0.stretch.start < dayStart - day && $0.stretch.end > dayStart
        })
    #expect(all.last?.goesOn == true)
    #expect(all.count > 200)

    var dice = Dice()
    var stretches = [3_600.0, day, 7 * day, 31 * day].map {
        DateInterval(start: time.now.date - $0, end: time.now.date)
    }
    stretches.append(DateInterval(start: dayStart, end: .distantFuture))
    // Stretches that begin and end anywhere, also in a peak, and also long before now.
    for _ in 0..<300 {
        let start = noticeMorning(Double(dice.roll(Int(end))))
        stretches.append(DateInterval(start: start, duration: Double(dice.roll(7_200))))
    }
    // And some that begin within a second or two of the end of a peak.
    for peak in all.suffix(100) {
        for offset in [-1.0, 0, 1] {
            stretches.append(DateInterval(start: peak.stretch.end + offset, duration: 60))
        }
    }
    for stretch in stretches {
        let found = try await trial.engine.peaks(in: stretch)
        let expected = all.filter {
            $0.stretch.start < stretch.end && $0.stretch.end > stretch.start
        }
        #expect(found == expected, "the stretch \(stretch)")
        if found != expected { break }
    }
}

/// A peak that began two days before the stretch has its whole start and length.
@Test func aPeakThatBeganTwoDaysBeforeTheStretchIsWhole() async throws {
    let began = now - 3 * day
    let rows = (0..<(3 * 1_440)).map {
        row(began + Double($0) * minute, began + Double($0 + 1) * minute)
    }
    let folder = try folder(with: rows)
    let time = PretendTime()
    time.pass(.seconds(now) + .seconds(30))
    let trial = try await EngineTrial(in: folder, time: time)

    let peaks = try await trial.engine.peaks(over: .hour)

    #expect(
        peaks.map { $0.stretch }
            == [DateInterval(start: noticeMorning(began), end: noticeMorning(now))])
}

/// The bound and the peak that began before it, of one stretch (plan 16, row 2).
@Test func aStretchIsReadWithThePeakThatGoesOnIntoItAndWithNoOverloadBeforeThat() async throws {
    let old = (0..<5).map {
        row(now - day + Double($0) * minute, now - day + Double($0 + 1) * minute)
    }
    // From two hours before the end to half an hour before it: it began before the last hour.
    let goingOn = (0..<90).map {
        row(now - 7_200 + Double($0) * minute, now - 7_200 + Double($0 + 1) * minute)
    }
    let folder = try folder(with: old + goingOn)
    // The record is closed again at once: the engine takes it after that.
    let read = try Record(folder: folder.url).overloadedMinutes(
        from: noticeMorning(now - 3_600), until: noticeMorning(now))
    let time = PretendTime()
    time.pass(.seconds(now) + .seconds(30))
    let trial = try await EngineTrial(in: folder, time: time)

    let before = await trial.engine.rowsRead
    let peaks = try await trial.engine.peaks(over: .hour)
    let rowsRead = await trial.engine.rowsRead - before

    #expect(read == goingOn)
    // The engine asks with that bound too: the rows of a day before are not read for the last hour.
    #expect(rowsRead == goingOn.count)
    #expect(
        peaks.map { $0.stretch }
            == [DateInterval(start: noticeMorning(now - 7_200), end: noticeMorning(now - 1_800))])
}
