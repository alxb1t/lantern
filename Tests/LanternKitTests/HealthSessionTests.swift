import Foundation
import LanternPretend
import Testing

@testable import LanternKit

extension Engine {
    /// Keeps a battery for a day so far back, as an engine of that day did.
    fileprivate func keepBattery(_ percent: Int, daysAgo: Int) throws {
        let date = time.now.date - Double(daysAgo) * 86_400
        let battery = Battery(cycles: 9, capacityPercent: percent, condition: "Normal")
        try record.keep(Dated(battery, date: date), as: .battery, on: Day(date, in: .gmt))
    }

    fileprivate func spoilTheRecord() throws {
        try record.database.run("DROP TABLE crash_day")
    }
}

@Test func theHistoryOfAnEngineThatHasReadNothingIsEmpty() async throws {
    let trial = try await EngineTrial()

    #expect(await trial.engine.healthHistory == HealthHistory())
}

@Test func theHistoryHasTheHealthItsDaysAndTheFirstDayOfTheRecord() async throws {
    let trial = try await EngineTrial()
    await trial.run(for: .seconds(11))
    let history = await trial.engine.healthHistory
    let today = Day(trial.time.now.date, in: .gmt)

    #expect(history.isAsked)
    #expect(history.health.battery?.value == .pretend)
    #expect(history.days.last?.day == today)
    #expect(history.days.last?.health.battery?.value == .pretend)
    #expect(history.began == today)
}

/// 364 days are 52 weeks. The record keeps its days for good, and says where it began.
@Test func theDaysGoBack364AndTheFirstDayAllTheWay() async throws {
    let trial = try await EngineTrial()
    for (percent, daysAgo) in [(99, 400), (98, 364), (97, 363)] {
        try await trial.engine.keepBattery(percent, daysAgo: daysAgo)
    }
    let history = await trial.engine.healthHistory
    let today = Day(trial.time.now.date, in: .gmt)

    #expect(history.days.map(\.day) == [today.adding(days: -363)])
    #expect(history.began == today.adding(days: -400))
}

@Test func aRecordThatCannotBeReadIsAsOneWithoutAHistory() async throws {
    let trial = try await EngineTrial()
    await trial.run(for: .seconds(11))
    try await trial.engine.spoilTheRecord()
    let history = await trial.engine.healthHistory

    #expect(history.days.isEmpty)
    #expect(history.began == nil)
    #expect(history.health.battery != nil)
}

/// How often the view was told.
@MainActor
private final class Shown {
    var all: [HealthContent] = []
}

/// A view on an engine, or on none.
@MainActor
private final class Trial {
    let shown = Shown()
    let session: HealthSession
    private var following: Task<Void, Never>?

    init(_ engine: Engine?, date: @escaping @MainActor () -> Date = { Date() }) {
        session = HealthSession(
            AppEngine {
                guard let engine else { throw CancellationError() }
                return engine
            }, clock: { ClockStyle(has24Hours: true, timeZone: .gmt) },
            date: date, show: { [shown] in shown.all.append($0) })
    }

    func follow() {
        following = Task { [session] in await session.follow() }
    }

    func rest() async {
        following?.cancel()
        await following?.value
    }

    func wait(until isSo: () -> Bool) async throws {
        while !isSo() { try await Task.sleep(for: .milliseconds(5)) }
    }
}

@MainActor
@Test(.timeLimit(.minutes(1)))
func theViewIsToldWhenItIsSeenAndAgainAfterItWasLeft() async throws {
    let engine = try await EngineTrial()
    await engine.run(for: .seconds(11))
    let trial = Trial(engine.engine)

    trial.follow()
    try await trial.wait { trial.shown.all.count == 1 }
    await trial.rest()
    #expect(trial.shown.all.count == 1)

    trial.session.leave()
    trial.follow()
    try await trial.wait { trial.shown.all.count == 2 }
    await trial.rest()
}

/// The app goes on without a record: the view says that there is nothing.
@MainActor
@Test(.timeLimit(.minutes(1)))
func withoutAnEngineTheViewIsToldThatNothingIsThere() async {
    let trial = Trial(nil)

    await trial.session.follow()

    #expect(
        trial.shown.all == [
            HealthContent(HealthHistory(isAsked: true), now: Date(), clock: .system)
        ])
}

/// How far the view's day has moved on.
@MainActor
private final class Later {
    var seconds: TimeInterval = 0
}

@MainActor
@Test(.timeLimit(.minutes(1)))
func theViewIsToldTheFiveValuesAndAfterMidnightTheyAreSaidAnew() async throws {
    let engine = try await EngineTrial()
    await engine.run(for: .seconds(11))
    let later = Later()
    let time = engine.time
    let trial = Trial(engine.engine, date: { time.now.date + later.seconds })
    trial.follow()
    try await trial.wait { trial.shown.all.count == 1 }
    #expect(trial.shown.all.last?.rows.count == 5)
    #expect(trial.shown.all.last?.firstDays?.hasPrefix("Trends start today") == true)

    later.seconds = 86_400
    await engine.run(for: .seconds(61))
    try await trial.wait { trial.shown.all.count > 1 }
    #expect(trial.shown.all.last?.firstDays?.hasPrefix("Trends started") == true)
    await trial.rest()
}
