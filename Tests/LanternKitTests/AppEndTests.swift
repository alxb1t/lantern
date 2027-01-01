import Foundation
import LanternPretend
import Synchronization
import Testing

@testable import LanternKit

/// A clock that stands still: who sleeps on it goes on when the test says so.
private final class HeldClock: Clock, Sendable {
    typealias Instant = ContinuousClock.Instant

    private struct Sleeper {
        var until: Instant?
        var waiting: CheckedContinuation<Void, Never>?
    }

    let now = ContinuousClock.now
    let minimumResolution = Duration.zero
    private let sleeper = Mutex(Sleeper())

    /// How long the one that sleeps wants to, from now. Nothing when nobody has asked.
    var asked: Duration? {
        sleeper.withLock(\.until).map { now.duration(to: $0) }
    }

    func sleep(until deadline: Instant, tolerance: Duration?) async throws {
        await withCheckedContinuation { waiting in
            sleeper.withLock { $0 = Sleeper(until: deadline, waiting: waiting) }
        }
    }

    func pass() {
        sleeper.withLock { sleeper in
            sleeper.waiting?.resume()
            sleeper.waiting = nil
        }
    }
}

/// A notice centre that never calls back, as macOS may not.
@MainActor
private final class SilentNoticeCenter: NoticeCenter {
    private(set) var isAsked = false
    private var waiting: [CheckedContinuation<NoticePermission, Never>] = []

    func permission() async -> NoticePermission {
        isAsked = true
        return await withCheckedContinuation { waiting.append($0) }
    }

    func ask() async -> Bool { false }
    func send(_ notice: Notice) async -> Bool { false }
    func listen(_ open: @escaping @MainActor (NoticeTarget) -> Void) {}

    /// At the end of the test, so that nothing of it stays behind.
    func answerAtLast() {
        for one in waiting { one.resume(returning: .refused) }
        waiting = []
    }
}

@MainActor
private final class Run {
    var isOver = false
}

/// How the app ended: by which of the two, and how often.
@MainActor
private final class Ended {
    var answers = 0
    var terminations = 0

    func follow(_ end: AppEnd, _ work: Task<Void, Never>) {
        end.follow(
            work, cancelledBy: [], answer: { self.answers += 1 },
            terminate: { self.terminations += 1 })
    }
}

/// macOS asks the app to end, and it answers when this run is over (plan 12, D5).
@MainActor
@Test(.timeLimit(.minutes(2)))
func anEngineWhoseNoticeIsNeverAnsweredHasEndedFiveSecondsAfterItWasAsked() async throws {
    let trial = try await EngineTrial(load: { _ in 189 })
    let center = SilentNoticeCenter()
    await trial.engine.sendNotices(through: Notifier(center, settings: trial.engine.settings))
    // Once a notification is on its way the pretend time stands still: the engine waits for its next reading.
    trial.time.beforeEachWait { [weak engine = trial.engine] in
        if await engine?.notices.overload != nil {
            try? await Task.sleep(for: .seconds(86_400))
        }
    }
    trial.time.give(.seconds(3_600))
    let app = AppEngine { trial.engine }
    let (clock, ran) = (HeldClock(), Run())
    let (end, ended) = (AppEnd(), Ended())

    let run = Task {
        await app.run(show: { _ in }, say: { _ in }, endingBy: clock)
        ran.isOver = true
    }
    ended.follow(end, run)
    while !center.isAsked { try await Task.sleep(for: .milliseconds(5)) }
    // Nobody has asked for the end: the bound does not run.
    #expect(clock.asked == nil)
    #expect(end.ask())
    while clock.asked == nil { try await Task.sleep(for: .milliseconds(5)) }

    #expect(clock.asked == .seconds(5))
    try await Task.sleep(for: .milliseconds(100))
    #expect(!ran.isOver)
    #expect(ended.answers == 0)
    clock.pass()
    while ended.answers == 0 { try await Task.sleep(for: .milliseconds(5)) }
    #expect(ran.isOver)
    #expect(ended.answers == 1)
    #expect(ended.terminations == 0)
    center.answerAtLast()
}

/// The bound is the longest an end takes, not the time of each.
@MainActor
@Test(.timeLimit(.minutes(1)))
func anEngineThatPutsAllInOrderIsNotKeptWaiting() async throws {
    let trial = try await EngineTrial()
    trial.time.beforeEachWait { try? await Task.sleep(for: .seconds(86_400)) }
    trial.time.give(.seconds(3_600))
    let app = AppEngine { trial.engine }
    let clock = HeldClock()
    var icons = 0

    let run = Task {
        await app.run(show: { _ in icons += 1 }, say: { _ in }, endingBy: clock)
    }
    while icons < 2 { try await Task.sleep(for: .milliseconds(5)) }
    run.cancel()

    // The clock never moves.
    await run.value
    clock.pass()
}

/// `Quit` and a signal: macOS has asked nothing and waits for nothing. One that asks when all is over is not told to
/// wait, for no answer would come.
@MainActor
@Test(.timeLimit(.minutes(1)))
func anAppWhoseWorkEndsByItselfTerminatesAndOwesNoAnswer() async throws {
    let (end, ended) = (AppEnd(), Ended())
    // Before the app has any work there is nothing to wait for.
    #expect(!end.ask())
    let work = Task<Void, Never> { try? await Task.sleep(for: .seconds(86_400)) }
    ended.follow(end, work)

    work.cancel()
    while ended.terminations == 0 { try await Task.sleep(for: .milliseconds(5)) }

    #expect(ended.terminations == 1)
    #expect(ended.answers == 0)
    #expect(!end.ask())
}
