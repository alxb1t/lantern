import Foundation
import LanternKit
import LanternPretend
import Testing

private let programs = [
    PretendProgram(id: 20, path: "/opt/acme/bin/loom", cores: 0.5, residentBytes: 8_192),
    // It works hard for a quarter of an hour, a day after the start, and is gone right after a reading.
    PretendProgram(
        id: 21, path: "/opt/acme/bin/weaver", cores: 4,
        life: .seconds(86_400) ..< .seconds(87_301)),
]

@Test func beforeTheFirstReadingThereIsNothingNow() async throws {
    let trial = try await EngineTrial()

    #expect(await trial.engine.now == nil)
    #expect(try await trial.minutes() == [])
}

@Test func nowIsWhatWasReadLast() async throws {
    let trial = try await EngineTrial(
        load: { $0 < .seconds(60) ? 2 : 85 }, onMains: { _ in false },
        processes: { programs.running(at: $0) })
    await trial.run(for: .seconds(301))

    let now = try #require(await trial.engine.now)
    #expect(now.date == trial.time.now.date - 1)
    #expect(now.load.oneMinute == 85)
    #expect(now.load.level == .busy)
    #expect(!now.isOnMains)
    #expect(
        now.processes == [
            ProcessUse(
                name: "loom", app: nil, cpuTime: .seconds(150), over: .seconds(300),
                residentBytes: 8_192)
        ])
}

@Test(arguments: [
    (0.0, LoadLevel.calm), (59.9, .calm), (60, .busy), (130, .busy), (130.1, .overloaded),
])
func theLevelOfTheLoadFollowsTheCores(load: Double, level: LoadLevel) {
    #expect(Load(oneMinute: load, fiveMinutes: 0, fifteenMinutes: 0, cores: 10).level == level)
    #expect(Load(oneMinute: load / 2, fiveMinutes: 0, fifteenMinutes: 0, cores: 5).level == level)
}

/// A day and an hour on battery, for its fewer rows.
private func dayAndHour() async throws -> EngineTrial {
    let trial = try await EngineTrial(
        load: { $0 / .seconds(100_000) }, onMains: { _ in false },
        processes: { programs.running(at: $0) })
    await trial.run(for: .seconds(90_000))
    return trial
}

@Test func theLastHourAndTheLastDayAreGiven() async throws {
    let trial = try await dayAndHour()

    let hour = try await trial.engine.minutes(over: .hour)
    let day = try await trial.engine.minutes(over: .day)

    #expect(hour.map(trial.seconds).first == 86_400...86_700)
    #expect(hour.map(trial.seconds).last == 89_700...90_000)
    #expect(hour.count == 12)
    #expect(day.count == 288)
    #expect(try await trial.engine.minutes(over: .week).count == 300)
}

@Test func theCPUTimeOfEachProcessIsAddedUpOverADayAndAWeek() async throws {
    let trial = try await dayAndHour()

    let day = try await trial.engine.cpuTime(over: .day)
    let week = try await trial.engine.cpuTime(over: .week)

    #expect(day.map(\.name) == ["loom", "weaver"])
    #expect(day.map(\.cpuTime) == [.seconds(43_200), .seconds(3_600)])
    #expect(day.map(\.over) == [.seconds(86_400), .seconds(86_400)])
    #expect(day.map(\.residentBytes) == [8_192, 1_048_576])
    #expect(week.map(\.cpuTime) == [.seconds(45_000), .seconds(3_600)])
}

/// As in a peak, or in a bar of the chart: each process at its highest, not on average.
@Test func theProcessesOfAMomentAreThoseOfItsRows() async throws {
    let trial = try await dayAndHour()
    let end = trial.time.now.date

    let then = try await trial.engine.processes(
        in: DateInterval(start: end - 3_600, end: end))
    let later = try await trial.engine.processes(
        in: DateInterval(start: end - 310, end: end - 10))
    let never = try await trial.engine.processes(
        in: DateInterval(start: end - 400_000, end: end - 300_000))

    #expect(then.map(\.name) == ["weaver", "loom"])
    #expect(then.map(\.cores) == [4, 0.5])
    #expect(then.map(\.over) == [.seconds(300), .seconds(300)])
    #expect(later.map(\.name) == ["loom"])
    #expect(never == [])
}

@Test(.timeLimit(.minutes(1))) func eachChangeIsToldToWhoListens() async throws {
    let trial = try await EngineTrial(processes: { programs.running(at: $0) })
    let changes = await trial.engine.changes()

    await trial.run(for: .seconds(60))

    let row = try #require(try await trial.minutes().first)
    var told: [Engine.Change] = []
    for await change in changes {
        told.append(change)
        if change == .minute(row) { break }
    }
    // The first reading of the processes has nothing to be compared with.
    #expect(told.count { $0 == .load } == 2)
    #expect(told.count { $0 == .processes } == 1)
    #expect(told.contains(.services([])))
    #expect(told.contains(.health))
    // The free space, once: it does not change.
    #expect(told.contains(.disk))
    #expect(told.count == 7)
}
