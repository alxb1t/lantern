import Foundation
import LanternPretend
import Testing

@testable import LanternKit

// The switches and the permission of the user, through the engine on a pretend Mac: plan 07, *Done when* and D5.

/// An overload from ten minutes on, and a battery that asks for service.
private func both(
    center: PretendNoticeCenter? = nil, isTold: Bool = true
) async throws -> NoticeTrial {
    try await NoticeTrial(busy: [600..<6_000], center: center, isTold: isTold) {
        $0.battery = PretendReader(
            Battery(cycles: 251, capacityPercent: 78, condition: "Service Recommended"))
    }
}

private let battery = "Battery: service recommended"

@Test func withTheSwitchOfTheHealthOffOnlyTheOverloadIsSent() async throws {
    let trial = try await both()
    try trial.engine.settings.change { $0.tellsOfHealth = false }

    await trial.run(until: 1_200)
    #expect(await trial.titles == ["Overloaded for 5 minutes"])

    // On again: the warning still holds, and is sent after the next reading of the health.
    try trial.engine.settings.change { $0.tellsOfHealth = true }
    await trial.run(until: 3_610)

    #expect(await trial.titles == ["Overloaded for 5 minutes", battery])
}

@Test func withTheSwitchOfTheOverloadOffOnlyTheHealthIsSent() async throws {
    let trial = try await both()
    try trial.engine.settings.change { $0.tellsOfOverload = false }

    await trial.run(until: 1_200)
    #expect(await trial.titles == [battery])

    // On again in the middle of the overload: it is told late, with the minutes it has lasted.
    try trial.engine.settings.change { $0.tellsOfOverload = true }
    await trial.run(until: 1_260)

    #expect(await trial.titles == [battery, "Overloaded for 10 minutes"])
}

/// The peak of a told overload is looked for in the record before another is told. While the switch is off, none will be:
/// a round of a new peak asks the record for no more than one of an engine that tells nobody (plan 16, D9).
@Test func withTheSwitchOfTheOverloadOffARoundOfANewPeakAsksTheRecordNothingForIt() async throws {
    // Told at 900. The second peak would be told at 5100, more than the hour after it.
    let busy = [600.0..<1_560, 4_800..<6_000]
    let off = try await NoticeTrial(busy: busy)
    let untold = try await NoticeTrial(busy: busy, isTold: false)
    await off.run(until: 1_800)
    await untold.run(until: 1_800)
    #expect(await off.sent.count == 1)
    try off.engine.settings.change { $0.tellsOfOverload = false }
    await off.run(until: 4_800)
    await untold.run(until: 4_800)
    let before = (await off.engine.statementsRun, await untold.engine.statementsRun)

    await off.run(until: 5_900)
    await untold.run(until: 5_900)

    let asked = await off.engine.statementsRun - before.0
    let needed = await untold.engine.statementsRun - before.1
    #expect(needed > 0)
    #expect(asked == needed)
}

/// The user may turn a switch off after the engine has asked for it, as while macOS asks them.
@Test func aNoticeWhoseSwitchIsOffAtTheSendingIsNotSent() async throws {
    let trial = try await NoticeTrial()
    let notifier = await Notifier(trial.center, settings: trial.engine.settings)
    let notice = Notice(
        kind: .overload, title: "Overloaded", text: "Load 189 on 10 cores.", target: .health)
    try trial.engine.settings.change { $0.tellsOfOverload = false }

    #expect(await notifier.send(notice) == .notSent)

    #expect(await trial.sent == [])
}

@Test func refusedNothingIsSentAndNobodyIsAskedAgain() async throws {
    let center = await PretendNoticeCenter(.refused)
    let trial = try await both(center: center)

    await trial.run(until: 3 * 3_600)

    #expect(await trial.sent == [])
    #expect(await center.asked == 0)
}

@Test func theUserIsAskedAtTheFirstMomentAndThenItIsSent() async throws {
    let center = await PretendNoticeCenter(.notAsked)
    let trial = try await NoticeTrial(busy: [600..<3_000], center: center)

    await trial.run(until: 899)
    #expect(await center.asked == 0)
    await trial.run(until: 900)

    #expect(await center.asked == 1)
    #expect(await trial.titles == ["Overloaded for 5 minutes"])
}

@Test func aUserWhoSaysNoIsAskedOnce() async throws {
    let center = await PretendNoticeCenter(.notAsked)
    await MainActor.run { center.answer = false }
    let trial = try await both(center: center)

    await trial.run(until: 3 * 3_600)

    #expect(await center.asked == 1)
    #expect(await trial.sent == [])
}

/// A user who has not answered the question yet.
@MainActor
private final class SilentCenter: NoticeCenter {
    private(set) var asked = 0
    private(set) var sent: [Notice] = []
    private var questions: [CheckedContinuation<Bool, Never>] = []

    func permission() async -> NoticePermission { .notAsked }

    func ask() async -> Bool {
        asked += 1
        return await withCheckedContinuation { questions.append($0) }
    }

    func send(_ notice: Notice) async -> Bool {
        sent.append(notice)
        return true
    }

    func listen(_ open: @escaping @MainActor (NoticeTarget) -> Void) {}

    /// Ends the questions, so that nothing is left waiting when the test is over.
    func leave() {
        for question in questions { question.resume(returning: false) }
        questions = []
    }
}

@Test(.timeLimit(.minutes(2)))
func whileTheQuestionIsOpenTheEngineReadsOnAsksOnceAndCanEnd() async throws {
    let center = SilentCenter()
    let trial = try await both(isTold: false)
    await trial.engine.sendNotices(through: Notifier(center, settings: trial.engine.settings))
    // Nothing waits for what goes beside the round: the question would hold it for good.
    trial.time.beforeEachWait { try? await Task.sleep(for: .milliseconds(1)) }
    trial.time.give(.seconds(1_000_000))
    let running = Task { await trial.engine.run() }

    try await wait { await center.asked != 0 }
    // An hour of readings later.
    let asked = trial.time.now.elapsed
    try await wait { trial.time.now.elapsed >= asked + .seconds(3_600) }
    running.cancel()
    await running.value

    #expect(await center.asked == 1)
    #expect(await center.sent == [])
    #expect(
        try await trial.trial.minutes().last.map { trial.trial.seconds(of: $0).upperBound } ?? 0
            > 3_000)
    await center.leave()
}
