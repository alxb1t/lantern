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

/// The app answers macOS when this run is over (plan 12, D5).
@MainActor
@Test(.timeLimit(.minutes(1)))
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

    let run = Task {
        await app.run(show: { _ in }, say: { _ in }, endingBy: clock)
        ran.isOver = true
    }
    while !center.isAsked { try await Task.sleep(for: .milliseconds(5)) }
    // Nobody has asked for the end: the bound does not run.
    #expect(clock.asked == nil)
    run.cancel()
    while clock.asked == nil { try await Task.sleep(for: .milliseconds(5)) }

    #expect(clock.asked == .seconds(5))
    try await Task.sleep(for: .milliseconds(100))
    #expect(!ran.isOver)
    clock.pass()
    await run.value
    #expect(ran.isOver)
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
