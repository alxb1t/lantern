import Foundation
import LanternPretend
import Testing

@testable import LanternKit

private let hour = 3_600.0
private let day = 86_400.0
/// The time began at eleven, so the first day has thirteen hours left.
private let midnight = 13 * hour
/// The health is first read so long after the first tick (plan 12, D9).
private let toTheHealth = Limits.healthAfterStart / .seconds(1)

private func trial(
    in folder: TemporaryFolder? = nil, time: PretendTime = PretendTime(), onMains: Bool = true,
    changing: (inout Mac) -> Void = { _ in }
) async throws -> EngineTrial {
    try await EngineTrial(in: folder, time: time, onMains: { _ in onMains }, changing: changing)
}

private func crashes(_ dates: [Date]) -> Crashes {
    Crashes(
        reports: dates.map { CrashReport(process: "weaver", date: $0, origin: .user) },
        unreadable: [])
}

@Test func theHealthIsWhatWasReadLast() async throws {
    let trial = try await trial { mac in
        mac.heat = PretendReader(.serious)
        mac.pressure = PretendReader(.warning)
        mac.drive = PretendReader(nil)
        mac.disk = PretendReader(Disk(bytes: 100, freeBytes: 3))
    }
    #expect(await trial.engine.health == Health())
    #expect(await trial.engine.overview.status(of: .health) == nil)
    #expect(await trial.engine.overview.status(of: .disk) == nil)

    await trial.run(for: .seconds(toTheHealth + 1))

    let health = await trial.engine.health
    let start = trial.time.now.date - 1
    #expect(health.battery == Dated(.pretend, date: start))
    #expect(health.drive == nil)
    #expect(
        health.heat
            == Dated(Heat(state: .serious, degrees: 42, secondsAboveNominal: 0), date: start))
    let memory = MemoryUse(pressure: .warning, memory: .pretend, secondsAboveNormal: 0)
    #expect(health.memory == Dated(memory, date: start))
    #expect(health.crashes == Dated(CrashCount(count: 0, newest: nil), date: start))
    #expect(health.disk == Dated(Disk(bytes: 100, freeBytes: 3), date: start))

    #expect(health.status(of: .battery) == .ok)
    #expect(health.status(of: .drive) == nil)
    #expect(health.status(of: .heat) == .watch)
    #expect(health.status(of: .memory) == .watch)
    // On a tie the first in the order of the view.
    #expect(health.worst == .heat)
    #expect(await trial.engine.overview.status(of: .health) == .watch)
    // The disk has a view of its own.
    #expect(await trial.engine.overview.status(of: .disk) == .warn)
}

/// The first tick is in the seconds in which the app starts: the health, which reads much, comes after them (plan 12,
/// D9). Whenever the engine begins to work, it is ten seconds after that.
@Test func theHealthIsReadTenSecondsAfterTheFirstTickAndThenByItsSchedule() async throws {
    let time = PretendTime()
    let times = Times()
    let trial = try await EngineTrial(
        time: time,
        changing: { mac in
            mac.heat = PretendReader {
                times.add(time.now.elapsed)
                return .nominal
            }
        })
    time.pass(.seconds(2))

    await trial.run(for: .seconds(9))
    #expect(times.take() == [])
    await trial.run(for: .seconds(2 * 3_600))

    #expect(times.take() == [12, 3_612])
}

@Test func aSwapOf8GBWithNormalPressureIsOK() async throws {
    let memory = Memory(
        bytes: 17_179_869_184, swapBytes: 9_663_676_416, swapUsedBytes: 8_589_934_592)
    let trial = try await trial { $0.memory = PretendReader(memory) }

    await trial.run(for: .seconds(toTheHealth + 1))

    let health = await trial.engine.health
    #expect(health.memory?.value.memory == memory)
    #expect(health.status(of: .memory) == .ok)
    #expect(await trial.engine.overview.status(of: .health) == .ok)
}

/// The swap is shown all the same.
@Test func withoutThePressureTheMemoryHasNoState() async throws {
    let trial = try await trial { $0.pressure = PretendReader(nil) }

    await trial.run(for: .seconds(toTheHealth + 1))

    #expect(await trial.engine.health.memory?.value.memory == .pretend)
    #expect(await trial.engine.health.status(of: .memory) == nil)
}

@Test func fortyFourCrashReportsHaveNoStateAndHealthIsOK() async throws {
    let time = PretendTime()
    let start = time.now.date
    let trial = try await trial(time: time) {
        $0.crashes = PretendReader(crashes((0..<44).map { start - Double($0) * 50_000 }))
    }

    await trial.run(for: .seconds(toTheHealth + 1))

    let health = await trial.engine.health
    #expect(health.crashes?.value.count == 44)
    #expect(health.crashes?.value.newest?.process == "weaver")
    #expect(health.crashes?.value.newest?.date == start)
    #expect(health.status(of: .crashes) == nil)
    #expect(health.worst != .crashes)
    #expect(await trial.engine.overview.status(of: .health) == .ok)
}

@Test func whatIsNotAvailableHasNoState() async throws {
    let trial = try await trial { mac in
        mac.battery = PretendReader(nil)
        mac.drive = PretendReader(nil)
        mac.heat = PretendReader(nil)
        mac.memory = PretendReader(nil)
        mac.pressure = PretendReader(nil)
        mac.crashes = PretendReader(nil)
        mac.disk = PretendReader(nil)
    }

    await trial.run(for: .seconds(toTheHealth + 1))

    #expect(await trial.engine.health == Health())
    #expect(await trial.engine.health.worst == nil)
    #expect(await trial.engine.overview.status(of: .health) == nil)
    #expect(await trial.engine.overview.status(of: .disk) == nil)
}

/// The value says so itself: `Engine.mayAsk` asks it.
@Test func onlyTheBatteryAndTheSsdAreAskedOnceADay() {
    #expect(HealthValue.allCases.filter(\.isAskedOnceADay) == [.battery, .drive])
}

/// The tools for the battery and the SSD give their answer once a day.
@Test(arguments: [true, false])
func theHealthIsReadByItsScheduleAndTheToolsOnceADay(onMains: Bool) async throws {
    let (heat, battery, drive) = (Counter(), Counter(), Counter())
    let trial = try await trial(onMains: onMains) { mac in
        mac.heat = PretendReader {
            heat.add()
            return .nominal
        }
        mac.battery = PretendReader {
            battery.add()
            return .pretend
        }
        mac.drive = PretendReader {
            drive.add()
            return .pretend
        }
    }

    await trial.run(for: .seconds(midnight - 1))
    #expect(battery.value == 1 && drive.value == 1)

    await trial.run(for: .seconds(day))
    #expect(battery.value == 2 && drive.value == 2)
    #expect(heat.value == (onMains ? 37 : 7))
}

/// A day counts as asked when an answer came: one that gave nothing, as a slow tool does just after a login, is asked
/// again with the next reading of the health (plan 12, D3).
@Test func aToolThatGaveNothingIsAskedAgainAnHourLater() async throws {
    let asked = Counter()
    let trial = try await trial { mac in
        mac.battery = PretendReader {
            asked.add()
            return asked.value == 1 ? nil : .pretend
        }
    }

    await trial.run(for: .seconds(toTheHealth + hour - 1))
    #expect(asked.value == 1)
    #expect(await trial.engine.health.battery == nil)

    await trial.run(for: .seconds(1))
    #expect(asked.value == 2)
    #expect(await trial.engine.health.battery?.value == .pretend)

    await trial.run(for: .seconds(midnight - hour - 1))
    #expect(asked.value == 2)
}

@Test func aToolThatGivesNothingIsAskedThreeTimesADay() async throws {
    let (times, time) = (Times(), PretendTime())
    let trial = try await trial(time: time) { mac in
        mac.battery = PretendReader {
            times.add(time.now.elapsed)
            return nil
        }
    }

    await trial.run(for: .seconds(midnight - 1))
    #expect(
        times.take().map { $0.rounded() } == [
            toTheHealth, toTheHealth + hour, toTheHealth + 2 * hour,
        ])

    await trial.run(for: .seconds(6 * hour))
    // To the second: a time late in the run comes out of the division a hair off.
    #expect(
        times.take().map { $0.rounded() } == [
            midnight + toTheHealth, midnight + toTheHealth + hour,
            midnight + toTheHealth + 2 * hour,
        ])
}

/// The wear comes from the drive itself, the self-test from the tool: without it the tool gave no answer.
@Test func aDriveWithoutItsSelfTestIsAskedAgain() async throws {
    let asked = Counter()
    let wear = Drive(selfTest: nil, log: Drive.pretend.log)
    let trial = try await trial { mac in
        mac.drive = PretendReader {
            asked.add()
            return asked.value == 1 ? wear : .pretend
        }
    }

    await trial.run(for: .seconds(toTheHealth + 1))
    #expect(await trial.engine.health.drive?.value == wear)

    await trial.run(for: .seconds(midnight - 2))
    #expect(asked.value == 2)
    #expect(await trial.engine.health.drive?.value == .pretend)
}

@Test func afterARestartAnAnswerIsNotAskedForAgainThatDay() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    let (battery, drive) = (Counter(), Counter())
    let change: (inout Mac) -> Void = { mac in
        mac.battery = PretendReader {
            battery.add()
            return .pretend
        }
        mac.drive = PretendReader {
            drive.add()
            return .pretend
        }
    }
    do {
        let first = try await trial(in: folder, time: time, changing: change)
        await first.run(for: .seconds(hour))
    }

    let second = try await trial(in: folder, time: time, changing: change)
    // What was read that day is there at once.
    #expect(
        await second.engine.health.drive
            == Dated(.pretend, date: time.now.date - hour + toTheHealth))
    await second.run(for: .seconds(3 * hour))
    #expect(battery.value == 1 && drive.value == 1)

    await second.run(for: .seconds(midnight))
    #expect(battery.value == 2 && drive.value == 2)
}

/// The record knows that there was a try, and not how many: the restart may add one.
@Test func afterARestartAToolThatGaveNothingIsAskedOnceMore() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    let battery = Counter()
    let change: (inout Mac) -> Void = { mac in
        mac.battery = PretendReader {
            battery.add()
            return nil
        }
    }
    do {
        let first = try await trial(in: folder, time: time, changing: change)
        await first.run(for: .seconds(toTheHealth + 1))
    }

    let second = try await trial(in: folder, time: time, changing: change)
    await second.run(for: .seconds(4 * hour))
    #expect(battery.value == 2)

    await second.run(for: .seconds(midnight))
    #expect(battery.value == 5)
}

/// The day before is no answer for today.
@Test func afterARestartOnAnotherDayNothingIsThereYet() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    do {
        let first = try await trial(in: folder, time: time)
        await first.run(for: .seconds(toTheHealth + 1))
    }
    time.pass(.seconds(day))

    let second = try await trial(in: folder, time: time)
    #expect(await second.engine.health == Health())
}

/// One reading that gives nothing takes nothing away on that day, and the value says when it was read. On the next day
/// it is not available.
@Test func aValueHoldsForItsDay() async throws {
    let time = PretendTime()
    let trial = try await trial(time: time) { mac in
        mac.disk = PretendReader { time.now.elapsed < .seconds(hour) ? .pretend : nil }
    }

    await trial.run(for: .seconds(midnight - 1))
    // The last reading of the first hour, with the load of that minute.
    #expect(
        await trial.engine.health.disk?.date == time.now.date - (midnight - 1) + (hour - 60))
    #expect(await trial.engine.overview.status(of: .disk) == .ok)

    // The reading of midnight.
    await trial.run(for: .seconds(2))
    #expect(await trial.engine.health.disk == nil)
    #expect(await trial.engine.overview.status(of: .disk) == nil)
}

@Test func theRecordKeepsTheLastReadingOfEachDay() async throws {
    let time = PretendTime()
    let trial = try await trial(time: time) { mac in
        mac.crashes = PretendReader(nil)
        mac.disk = PretendReader {
            Disk(bytes: 1_000_000, freeBytes: 500_000 - Int(time.now.elapsed / .seconds(hour)))
        }
    }

    await trial.run(for: .seconds(midnight + day + 2 * hour + toTheHealth))

    let trend = try await trial.engine.healthTrend(days: 30)
    #expect(trend.map(\.day.number) == [20_261_231, 20_270_101, 20_270_102])
    #expect(trend.map(\.health.disk?.value.freeBytes) == [499_988, 499_964, 499_961])
    #expect(trend.map(\.health.battery?.value) == [.pretend, .pretend, .pretend])
    #expect(
        try await trial.engine.healthTrend(days: 2).map(\.day.number) == [20_270_101, 20_270_102])
}

/// A reading above nominal stands for the hour before it.
@Test func theHoursAboveNominalAreAddedUpOverTheDay() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    // Above nominal at the readings of the hours 0, 2, 3 and 5.
    let change: (inout Mac) -> Void = { mac in
        mac.heat = PretendReader {
            [0, 2, 3, 5].contains(Int(time.now.elapsed / .seconds(hour))) ? .fair : .nominal
        }
    }
    do {
        let first = try await trial(in: folder, time: time, changing: change)
        // Nobody knows how long the first had been so.
        await first.run(for: .seconds(hour))
        #expect(await first.engine.health.heat?.value.secondsAboveNominal == 0)
        await first.run(for: .seconds(2.5 * hour))
        #expect(await first.engine.health.heat?.value.secondsAboveNominal == 2 * hour)
    }
    let second = try await trial(in: folder, time: time, changing: change)
    // It reads at 3.5 and at 4.5 hours, and at 5.5.
    await second.run(for: .seconds(2 * hour + toTheHealth))
    #expect(await second.engine.health.heat?.value.secondsAboveNominal == 3 * hour)
    await second.run(for: .seconds(midnight))
    #expect(await second.engine.health.heat?.value.secondsAboveNominal == 0)
    #expect(
        try await second.engine.healthTrend(days: 2).first?.health.heat?.value.secondsAboveNominal
            == 3 * hour)
}

@Test func theTimeAsleepIsNotAboveNominal() async throws {
    // It falls asleep ten minutes after a reading, and wakes hours later: the next reading is then soon due.
    let woken = Limits.afterAWake / .seconds(1)
    let trial = try await trial(
        time: PretendTime(asleep: [.seconds(toTheHealth + hour + 600) ..< .seconds(7 * hour)])
    ) { $0.heat = PretendReader(.fair) }

    await trial.run(for: .seconds(7 * hour + woken))

    // The moment after the wake, up to that reading, is time awake.
    #expect(await trial.engine.health.heat?.value.secondsAboveNominal == hour + 600 + woken)
}

/// The readings between that and the last gave nothing: nobody knows how it was.
@Test func aReadingStandsForNoMoreThanOneInterval() async throws {
    let time = PretendTime()
    let trial = try await trial(time: time) { mac in
        mac.heat = PretendReader {
            (.seconds(toTheHealth + 1)..<(.seconds(5 * hour))).contains(time.now.elapsed)
                ? nil : .fair
        }
    }

    await trial.run(for: .seconds(5 * hour + toTheHealth))

    #expect(await trial.engine.health.heat?.value.secondsAboveNominal == hour)
}

/// Counted as for the heat: a reading above normal stands for the hour before it (plan 06, D2 and D4).
@Test func theHoursOfThePressureAreAddedUpOverTheDay() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    // Above normal at the readings of the hours 0, 2, 3 and 5.
    let change: (inout Mac) -> Void = { mac in
        mac.pressure = PretendReader {
            switch Int(time.now.elapsed / .seconds(hour)) {
            case 0, 2, 3: .warning
            case 5: .critical
            default: .normal
            }
        }
    }
    func seconds(_ engine: Engine) async -> Double? {
        await engine.health.memory?.value.secondsAboveNormal
    }
    do {
        let first = try await trial(in: folder, time: time, changing: change)
        await first.run(for: .seconds(hour))
        #expect(await seconds(first.engine) == 0)
        await first.run(for: .seconds(2.5 * hour))
        #expect(await seconds(first.engine) == 2 * hour)
    }
    let second = try await trial(in: folder, time: time, changing: change)
    await second.run(for: .seconds(2 * hour + toTheHealth))
    #expect(await seconds(second.engine) == 3 * hour)
    await second.run(for: .seconds(midnight))
    #expect(await seconds(second.engine) == 0)
    #expect(
        try await second.engine.healthTrend(days: 2).first?.health.memory?.value.secondsAboveNormal
            == 3 * hour)
}

/// Nobody counted then: there is no figure, and no zero. What was counted earlier in the day stays.
@Test func withoutThePressureNothingIsCounted() async throws {
    let time = PretendTime()
    let trial = try await trial(time: time) { mac in
        mac.pressure = PretendReader {
            (.seconds(2 * hour)..<(.seconds(3 * hour))).contains(time.now.elapsed) ? .warning : nil
        }
    }
    func seconds() async -> Double? {
        await trial.engine.health.memory?.value.secondsAboveNormal
    }

    await trial.run(for: .seconds(2 * hour - 1))
    #expect(await trial.engine.health.memory?.value.memory == .pretend)
    #expect(await seconds() == nil)

    await trial.run(for: .seconds(toTheHealth + 1))
    #expect(await seconds() == 0)
    await trial.run(for: .seconds(2 * hour))
    #expect(await seconds() == 0)
}

/// The reports go back 30 days, so the days before the first one have their counts too. What macOS clears away later
/// was a crash all the same.
@Test func theCrashesAreCountedByTheirDay() async throws {
    let time = PretendTime()
    let start = time.now.date
    let trial = try await trial(time: time) { mac in
        mac.crashes = PretendReader {
            time.now.elapsed < .seconds(hour)
                ? crashes([start - 600, start - 1_200, start - 5 * day])
                : crashes([start + 1_800, start - 600])
        }
    }

    await trial.run(for: .seconds(hour + toTheHealth))

    let trend = try await trial.engine.healthTrend(days: 60)
    #expect(trend.first?.day.number == 20_261_201)
    #expect(trend.count == 31)
    let withCrashes = trend.filter { $0.crashReports != 0 }
    #expect(withCrashes.map(\.day.number) == [20_261_226, 20_261_231])
    #expect(withCrashes.map(\.crashReports) == [1, 2])
    #expect(trend.dropLast().allSatisfy { $0.health == Health() })
    #expect(await trial.engine.health.crashes?.value.count == 2)
}

@Test func afterThirtyOneDaysTheMinuteRowsAreGoneAndTheHealthRowsAreNot() async throws {
    let trial = try await trial(onMains: false)
    await trial.run(for: .seconds(hour))
    let first = DateInterval(start: trial.time.now.date - hour, duration: hour)
    #expect(try await trial.engine.minutes(in: first).count == 12)

    for _ in 0..<31 {
        trial.time.pass(.seconds(day - hour))
        await trial.run(for: .seconds(hour))
    }

    #expect(try await trial.engine.minutes(in: first) == [])
    #expect(try await trial.engine.historyBegan() ?? .distantPast > first.end)
    let trend = try await trial.engine.healthTrend(days: 400)
    #expect(trend.count { $0.health.battery != nil } == 32)
    #expect(trend.first { $0.health.battery != nil }?.day.number == 20_261_231)
}

/// It hangs alone: the others are there, and the engine goes on.
@Test(.timeLimit(.minutes(2)))
func aBatteryThatHangsHoldsUpNoOther() async throws {
    let isOver = DispatchSemaphore(value: 0)
    defer { isOver.signal() }
    var mac = Mac.pretend()
    mac.battery = PretendReader {
        isOver.wait()
        isOver.signal()
        return .pretend
    }
    let time = PretendTime()
    let folder = try TemporaryFolder()
    let engine = try Engine(
        mac: mac, folder: folder.url, time: time, patience: .seconds(60), timeZone: .gmt)
    // The time stands still until the others are there.
    time.beforeEachWait { [weak engine, time] in
        // The health is asked for ten seconds after the first tick.
        guard time.now.elapsed >= Limits.healthAfterStart else { return }
        while !Task.isCancelled, let health = await engine?.health,
            health.drive == nil || health.heat == nil || health.memory == nil || health.disk == nil
        { await Task.yield() }
    }

    time.give(.seconds(600))
    await engine.run()

    #expect(try await engine.minutes(over: .hour).count == 10)
    #expect(await engine.health.battery == nil)
}

/// The record is read by every later Lantern: what stands in it stays as it is.
@Test func theRowsOfTheHealthAreWrittenLikeThis() async throws {
    let folder = try TemporaryFolder()
    do {
        let time = PretendTime()
        let start = time.now.date
        let trial = try await trial(in: folder, time: time) { mac in
            mac.crashes = PretendReader(crashes([start]))
            mac.pressure = PretendReader(.warning)
            mac.heat = PretendReader(.fair)
        }
        await trial.run(for: .seconds(toTheHealth + 1))
    }

    try await folder.engineIsGone()
    let database = try Database(file: folder.url.appending(path: "lantern.db"))
    let rows = try database.rows(
        "SELECT day || ' ' || what || ' ' || read || ' ' || value FROM health ORDER BY what"
    ) { $0.text(0) ?? "" }
    #expect(
        rows == [
            #"20261231 battery 1798714810 {"capacityPercent":96,"condition":"Good","cycles":120}"#,
            #"20261231 crashes 1798714810 {"count":1,"newest":{"date":1798714800,"origin":"user","process":"weaver"}}"#,
            #"20261231 disk 1798714810 {"bytes":500000000000,"freeBytes":200000000000}"#,
            #"20261231 drive 1798714810 {"log":{"bytesWritten":8000000000000,"criticalWarning":0,"percentageUsed":2},"selfTest":"Verified"}"#,
            #"20261231 heat 1798714810 {"degrees":42,"secondsAboveNominal":0,"state":1}"#,
            #"20261231 memory 1798714810 {"memory":{"bytes":17179869184,"swapBytes":0,"swapUsedBytes":0},"pressure":2,"secondsAboveNormal":0}"#,
        ])
}

/// A day of the memory was once kept without its hours above normal: it is still read, and nobody counted them.
@Test func aDayOfTheMemoryWithoutItsHoursIsReadAsOneThatNobodyCounted() throws {
    let folder = try TemporaryFolder()
    let record = try Record(folder: folder.url)
    try record.database.run(
        #"INSERT INTO health VALUES (20261231, 'memory', 1798714800, '{"pressure":2}')"#)
    let day = Day(number: 20_261_231)

    let memory = try record.health(from: day, to: day).first?.health.memory

    #expect(memory?.value == MemoryUse(pressure: .warning, memory: nil))
}

@Test(.timeLimit(.minutes(2))) func theHealthIsToldOnceAReading() async throws {
    let trial = try await trial()

    #expect(await trial.told(in: .seconds(toTheHealth + 1)).count { $0 == .health } == 1)
    await trial.run(for: .seconds(hour - 60))
    #expect(await trial.told(in: .seconds(58)).count { $0 == .health } == 0)
    #expect(await trial.told(in: .seconds(1)).count { $0 == .health } == 1)
}

/// Warm and short of memory at each reading.
private func alwaysAboveNormal(_ mac: inout Mac) {
    mac.heat = PretendReader(.fair)
    mac.pressure = PretendReader(.warning)
}

extension Engine {
    /// No row of the health is taken any more, as on a full disk. What was kept is still read.
    fileprivate func refuseTheRowsOfTheHealth() throws {
        try record.database.run(
            "CREATE TRIGGER full BEFORE INSERT ON health BEGIN SELECT RAISE(ABORT, 'full'); END")
    }

    fileprivate func loseTheTableOfTheHealth() throws {
        try record.database.run("DROP TABLE health")
    }
}

@Test func theHoursGoOnWhenTheRecordCannotBeWritten() async throws {
    let trial = try await trial(changing: alwaysAboveNormal)
    await trial.run(for: .seconds(hour))
    try await trial.engine.refuseTheRowsOfTheHealth()

    await trial.run(for: .seconds(3 * hour + toTheHealth))

    let health = await trial.engine.health
    #expect(health.heat?.value.secondsAboveNominal == 4 * hour)
    #expect(health.memory?.value.secondsAboveNormal == 4 * hour)
}

@Test func heatAndPressureAreStillFollowedWhenTheRecordCannotBeRead() async throws {
    let time = PretendTime()
    let trial = try await trial(time: time) { mac in
        mac.heat = PretendReader { time.now.elapsed < .seconds(hour / 2) ? .nominal : .serious }
        mac.pressure = PretendReader {
            time.now.elapsed < .seconds(hour / 2) ? .normal : .critical
        }
    }
    await trial.run(for: .seconds(toTheHealth + 1))
    try await trial.engine.loseTheTableOfTheHealth()

    // Into the next day, of which nothing was read yet.
    await trial.run(for: .seconds(midnight + hour))

    let health = await trial.engine.health
    #expect(health.heat?.value.state == .serious)
    #expect(health.memory?.value.pressure == .critical)
    #expect(health.heat.map { Day($0.date, in: .gmt) } == Day(time.now.date, in: .gmt))
    #expect(health.memory.map { Day($0.date, in: .gmt) } == Day(time.now.date, in: .gmt))
}

@Test func aReadingInTheLastHalfSecondOfADayIsOfThatDay() async throws {
    // At noon and each hour from there, less 0.4 seconds: the thirteenth is the last of the day.
    let time = PretendTime(
        date: Date(timeIntervalSince1970: 1_798_714_800 + hour - 0.4 - toTheHealth))
    let trial = try await trial(time: time, changing: alwaysAboveNormal)

    await trial.run(for: .seconds(14 * hour + 1 + toTheHealth))

    let days = try await trial.engine.healthTrend(days: 2)
    #expect(days.map { $0.health.heat?.value.secondsAboveNominal } == [12 * hour, 2 * hour])
    #expect(days.map { $0.health.memory?.value.secondsAboveNormal } == [12 * hour, 2 * hour])
}
