import Foundation
import LanternPretend
import Synchronization
import Testing

@testable import LanternKit

private let clock = ClockStyle(has24Hours: true, timeZone: .gmt)

/// What the view was told, in its order.
@MainActor
private final class Shown {
    var all: [HogsContent] = []
    var processes: HogsContent.Processes? { all.last?.processes }

    func wait(until isSo: (HogsContent) -> Bool) async throws {
        while !(all.last.map(isSo) ?? false) { try await Task.sleep(for: .milliseconds(5)) }
    }
}

/// How often the record was asked, and for what.
private final class Questions: Sendable {
    private let periods = Mutex<[HogsPeriod]>([])
    var all: [HogsPeriod] { periods.withLock(\.self) }
    func add(_ period: HogsPeriod) { periods.withLock { $0.append(period) } }
}

/// A view on an engine with one busy program, followed until the trial ends.
@MainActor
private final class Trial {
    let engine: EngineTrial
    let session: HogsSession
    let shown = Shown()
    let questions = Questions()
    private var following: Task<Void, Never>?

    init(load: @escaping @Sendable (Duration) -> Double? = { _ in 1 }) async throws {
        let time = PretendTime()
        let engine = try await EngineTrial(
            time: time, load: load,
            processes: { time in
                [PretendProgram(id: 20, path: "/opt/acme/bin/loom", cores: 0.5)].running(at: time)
            })
        self.engine = engine
        session = HogsSession(
            AppEngine { engine.engine }, clock: { clock },
            ask: { [questions] period in
                questions.add(period)
                return await engine.engine.hogs(over: period)
            }, show: { [shown] in shown.all.append($0) })
        follow()
        try await shown.wait { $0.processes != nil }
    }

    func follow() {
        following = Task { [session] in await session.follow() }
    }

    func rest() async {
        following?.cancel()
        await following?.value
    }

    /// Waits until the record was asked so often, and has answered each time.
    func wait(questions count: Int) async throws {
        while questions.all.count < count { try await Task.sleep(for: .milliseconds(5)) }
        await session.settled()
    }
}

@MainActor
@Test func theSwitchesAreChosenAtOnceAndStayWhenTheViewIsLeft() async throws {
    let shown = Shown()
    let session = HogsSession(AppEngine { throw RecordError.inUse }) { shown.all.append($0) }
    #expect(session.content.list == .processes)
    #expect(session.content.period == .day)

    session.choose(HogsList.services)
    session.choose(HogsPeriod.week)
    #expect(shown.all.map(\.list) == [.services, .services])
    #expect(shown.all.map(\.period) == [.day, .week])

    session.leave()
    #expect(session.content.list == .services)
    #expect(session.content.period == .week)
}

@Test func theSwitchesHaveTheirWords() {
    #expect(HogsList.allCases.map(\.name) == ["Processes", "Services"])
    #expect(HogsPeriod.allCases.map(\.name) == ["24 hours", "7 days"])
}

/// Without an engine there is no history: the list is there and empty.
@MainActor
@Test(.timeLimit(.minutes(2)))
func withoutAnEngineTheListIsEmpty() async throws {
    let shown = Shown()
    let session = HogsSession(AppEngine { throw RecordError.inUse }) { shown.all.append($0) }
    await session.follow()
    await session.settled()
    #expect(shown.processes?.rows == [])
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func eachNewRowOfTheRecordIsInTheList() async throws {
    let trial = try await Trial()
    #expect(trial.shown.processes?.rows == [])

    await trial.engine.run(for: .seconds(120))
    try await trial.shown.wait { $0.processes?.rows.first?.cpuTime == "1 min" }
    #expect(trial.shown.processes?.rows.map(\.name) == ["loom"])
    #expect(trial.shown.processes?.title.hasPrefix("CPU time since") == true)

    await trial.engine.run(for: .seconds(120))
    try await trial.shown.wait { $0.processes?.rows.first?.cpuTime == "2 min" }
    await trial.rest()
}

/// Seven days are many rows to add up: while the view stays open they are asked for every fifth minute.
@MainActor
@Test(.timeLimit(.minutes(2)))
func theWeekIsAskedForEveryFifthRowAndTheDayForEach() async throws {
    let trial = try await Trial()
    trial.session.choose(HogsPeriod.week)
    try await trial.wait(questions: 2)

    await trial.engine.run(for: .seconds(300))
    try await trial.wait(questions: 3)
    #expect(trial.questions.all == [.day, .week, .week])
    #expect(trial.shown.processes?.rows.first?.cpuTime == "2 min")

    trial.session.choose(HogsPeriod.day)
    try await trial.wait(questions: 4)
    await trial.engine.run(for: .seconds(60))
    try await trial.wait(questions: 5)
    #expect(trial.questions.all == [.day, .week, .week, .day, .day])
    await trial.rest()
}

/// The list of services has nothing to ask the record. Coming back the processes are asked for anew.
@MainActor
@Test(.timeLimit(.minutes(2)))
func whileTheServicesAreChosenTheRecordIsNotAsked() async throws {
    let trial = try await Trial(load: { $0 < .seconds(600) ? 1 : nil })
    trial.session.choose(HogsList.services)
    await trial.engine.run(for: .seconds(900))
    // No data any more: the view has seen the run as far as there.
    try await trial.shown.wait { $0.processes?.isLit == false }
    await trial.session.settled()
    #expect(trial.questions.all == [.day])

    trial.session.choose(HogsList.processes)
    try await trial.wait(questions: 2)
    try await trial.shown.wait { $0.processes?.rows.isEmpty == false }
    // Rows of the run that the view has not taken in yet ask once more each, now that the processes are chosen.
    #expect(trial.questions.all.count >= 2 && trial.questions.all.allSatisfy { $0 == .day })
    await trial.rest()
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func theLastBarIsNoLongerLitWhenThereIsNoData() async throws {
    let trial = try await Trial(load: { $0 < .seconds(120) ? 1 : nil })
    await trial.engine.run(for: .seconds(60))
    try await trial.shown.wait { $0.processes?.isLit == true }

    await trial.engine.run(for: .seconds(900))
    try await trial.shown.wait { $0.processes?.isLit == false }
    await trial.rest()
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func whatTheViewSaidIsDroppedWhenItIsLeft() async throws {
    let trial = try await Trial()
    await trial.rest()

    trial.session.leave()

    #expect(trial.session.content.processes == nil)
}

/// The answer for the day comes after the week was chosen and answered.
@MainActor
@Test(.timeLimit(.minutes(2)))
func anAnswerThatComesTooLateCountsForNothing() async throws {
    let engine = try await EngineTrial()
    let (gate, open) = AsyncStream<Void>.makeStream()
    let asked = Questions()
    let shown = Shown()
    let session = HogsSession(
        AppEngine { engine.engine }, clock: { clock },
        ask: { period in
            asked.add(period)
            if period == .day { for await _ in gate {} }
            return HogsDay(period: period, end: engine.time.now.date)
        }, show: { shown.all.append($0) })
    let following = Task { await session.follow() }
    while asked.all.isEmpty { try await Task.sleep(for: .milliseconds(5)) }

    session.choose(HogsPeriod.week)
    try await shown.wait { $0.processes != nil }
    open.finish()
    await session.settled()

    #expect(shown.processes?.title == "CPU time over the last 7 days")
    following.cancel()
    await following.value
}

/// Runs a task, and the actor it asks, each time on a new thread: the pool that all tests share may have none free for
/// a long time, and who waits with a held thread would wait as long.
private final class OwnThreads: TaskExecutor {
    func enqueue(_ job: consuming ExecutorJob) {
        let job = UnownedJob(job)
        Thread.detachNewThread { job.runSynchronously(on: self.asUnownedTaskExecutor()) }
    }
}

/// Tells of this from another thread, and holds the main thread until it is told: the view is handed the change, and has
/// not looked at it yet.
@MainActor
private func handOver(_ change: Engine.Change, by engine: Engine) {
    let isTold = DispatchSemaphore(value: 0)
    Task.detached(executorPreference: OwnThreads()) {
        await engine.tell(change)
        isTold.signal()
    }
    isTold.wait()
}

/// The window leaves the view and then cancels: a change that was handed over by then still comes (plan 12, R7-4).
@MainActor
@Test(
    .timeLimit(.minutes(2)),
    arguments: [
        Engine.Change.asleep(DateInterval(start: .now, duration: 60)),
        .minute(Minute(start: .now - 300, end: .now, load: 1, cores: 10)),
    ])
func aChangeThatComesAfterTheViewWasLeftPutsNothingBack(change: Engine.Change) async throws {
    let trial = try await Trial()
    await trial.session.settled()
    let asked = trial.questions.all.count

    handOver(change, by: trial.engine.engine)
    trial.session.leave()
    await trial.rest()
    await trial.session.settled()

    #expect(trial.questions.all.count == asked)
    #expect(trial.session.content.processes == nil)
}
