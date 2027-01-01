import Foundation
import LanternPretend
import Synchronization
import Testing

@testable import LanternKit

// The overload notification where the engine's time does not run evenly: a sleep, a quit, a late answer, a clock that
// somebody sets, a record that cannot be written. Plan 07, D2, D5 and D8.

/// Does this once, at the first reading of the load from this second on.
private func once(
    at second: Double, _ time: PretendTime, _ work: @escaping @Sendable () -> Void
) -> (inout Mac) -> Void {
    let isDone = Counter()
    return { mac in
        let load = mac.load
        mac.load = PretendReader {
            if isDone.value == 0, time.now.elapsed >= .seconds(second) {
                isDone.add()
                work()
            }
            return load.read().value
        }
    }
}

/// The lid is closed while the readings of a round are out: the eight hours of the sleep are no overload.
@Test func aSleepInTheMiddleOfARoundTellsNoOverload() async throws {
    let time = PretendTime(asleep: [.seconds(691)..<Duration.seconds(29_500)])
    let trial = try await NoticeTrial(
        busy: [600..<40_000], time: time,
        changing: once(at: 690, time) { time.pass(.seconds(28_810)) })

    await trial.run(until: 29_700)
    #expect(await trial.sent == [])
    await trial.run(until: 29_900)

    #expect(await trial.titles == ["Overloaded for 5 minutes"])
}

/// A short sleep in a told peak: it is the same peak, also when the hour is over.
@Test func aShortSleepInAToldPeakSendsNoSecond() async throws {
    let time = PretendTime(asleep: [.seconds(1_000)..<Duration.seconds(1_200)])
    let trial = try await NoticeTrial(busy: [600..<9_000], time: time)

    await trial.run(until: 9_000)

    #expect(await trial.sent.count == 1)
}

/// After more than five minutes of sleep it is a new peak, told when the hour of the first is over.
@Test func aSleepOfMoreThanFiveMinutesBeginsANewPeak() async throws {
    let time = PretendTime(asleep: [.seconds(1_000)..<Duration.seconds(1_400)])
    let trial = try await NoticeTrial(busy: [600..<9_000], time: time)

    await trial.run(until: 4_499)
    #expect(await trial.sent.count == 1)
    await trial.run(until: 4_500)

    #expect(await trial.sent.count == 2)
    #expect(
        await trial.sent.last?.target
            == .peak(DateInterval(start: noticeMorning(1_400), end: noticeMorning(4_500))))
}

@Test func aSleepBeforeTheFiveMinutesStartsTheCountAnew() async throws {
    let time = PretendTime(asleep: [.seconds(800)..<Duration.seconds(830)])
    let trial = try await NoticeTrial(busy: [600..<3_000], time: time)

    await trial.run(until: 1_129)
    #expect(await trial.sent == [])
    await trial.run(until: 1_130)

    #expect(await trial.titles == ["Overloaded for 5 minutes"])
}

/// The app is quit during the readings of the round that reaches the five minutes.
@Test(.timeLimit(.minutes(2)), arguments: [NoticePermission.allowed, .notAsked])
func aQuitInTheRoundOfTheFiveMinutesAsksNothingAndSendsNothing(
    permission: NoticePermission
) async throws {
    let time = PretendTime()
    let run = Mutex<Task<Void, Never>?>(nil)
    let center = await PretendNoticeCenter(permission)
    let trial = try await NoticeTrial(
        busy: [600..<3_000], time: time, center: center,
        changing: once(at: 900, time) { run.withLock { $0?.cancel() } })

    time.give(.seconds(2_000))
    let task = Task { await trial.engine.run() }
    run.withLock { $0 = task }
    await task.value

    #expect(await center.asked == 0)
    #expect(await center.sent == [])
}

/// A user who answers the question when the test says so.
@MainActor
private final class LateCenter: NoticeCenter {
    private(set) var asked = 0
    private(set) var sent: [Notice] = []
    private var isAllowed = false
    private var questions: [CheckedContinuation<Void, Never>] = []

    func permission() async -> NoticePermission { isAllowed ? .allowed : .notAsked }
    func ask() async -> Bool {
        asked += 1
        if !isAllowed { await withCheckedContinuation { questions.append($0) } }
        return true
    }
    func send(_ notice: Notice) async -> Bool {
        sent.append(notice)
        return true
    }
    func listen(_ open: @escaping @MainActor (NoticeTarget) -> Void) {}

    func allow() {
        isAllowed = true
        for question in questions { question.resume() }
        questions = []
    }
}

/// Asked in one overload and allowed in the next: what is sent is of that one.
@Test(.timeLimit(.minutes(1)))
func aLateAllowSendsTheFiguresOfThen() async throws {
    let trial = try await NoticeTrial(busy: [600..<960, 2_400..<6_000], isTold: false)
    let center = LateCenter()
    await trial.engine.sendNotices(through: Notifier(center, settings: trial.engine.settings))
    // The question comes at 900, and stays open until the second overload is 16 minutes old.
    trial.time.beforeEachWait { [weak engine = trial.engine, time = trial.time] in
        let now = time.now.elapsed
        guard now >= .seconds(900) else { return }
        // The pretend time stands still until the question is there.
        while !Task.isCancelled, await center.asked == 0 {
            try? await Task.sleep(for: .milliseconds(5))
        }
        guard now >= .seconds(3_360) else { return }
        await center.allow()
        await engine?.settle()
    }

    await trial.run(until: 3_600)

    #expect(await center.asked == 1)
    #expect(await center.sent.map(\.title) == ["Overloaded for 16 minutes"])
}

/// The user's answer comes late: this much of the pretend time passes first, with no round of the engine.
private actor SlowSender: NoticeSender {
    private let time: PretendTime
    private let pass: Duration
    private(set) var tried = 0

    init(_ time: PretendTime, passes pass: Duration) {
        self.time = time
        self.pass = pass
    }

    func send(_ notice: Notice) -> NoticeAnswer {
        tried += 1
        if tried > 1 { return .sent }
        time.pass(pass)
        return .lookAgain
    }
}

/// Allowed after the Mac has slept, and before its next round: what was read before the sleep is not told.
/// And allowed when the load has not been read for so long that there is no data.
@Test(arguments: [true, false])
func aLateAllowBeforeTheNextRoundTellsNothingOld(hasSlept: Bool) async throws {
    let time = PretendTime(asleep: hasSlept ? [.seconds(901)..<Duration.seconds(1_500)] : [])
    let trial = try await NoticeTrial(busy: [600..<3_000], time: time, isTold: false)
    let sender = SlowSender(time, passes: .seconds(600))
    await trial.engine.sendNotices(through: sender)

    await trial.run(until: 900)

    #expect(await sender.tried == 1)
}

/// The same peak also when the clock was set while it goes on.
@Test(arguments: [7_200.0, -7_200])
func theClockSetInAToldOverloadSendsNoSecond(seconds: Double) async throws {
    let trial = try await NoticeTrial(busy: [600..<9_000])
    await trial.run(until: 1_800)

    trial.time.setClock(by: seconds)
    await trial.run(until: 9_000)

    #expect(await trial.sent.count == 1)
}

extension Engine {
    fileprivate func dropNotices() throws {
        try record.database.run("DROP TABLE notice")
    }
}

@Test(.timeLimit(.minutes(2))) func aSendingThatCannotBeWrittenIsToldAndStaysKnown() async throws {
    let trial = try await NoticeTrial(busy: [600..<3_000]) {
        $0.heat = PretendReader(HeatState.critical)
    }
    try await trial.engine.dropNotices()

    let told = await trial.trial.told(in: .seconds(900))

    #expect(await trial.titles == ["Heat: critical", "Overloaded for 5 minutes"])
    #expect(
        told.contains {
            guard case .notRecorded(let reason) = $0 else { return false }
            return reason.contains("notice")
        })
    await trial.run(until: 3_000)
    #expect(await trial.sent.count == 2)
}
