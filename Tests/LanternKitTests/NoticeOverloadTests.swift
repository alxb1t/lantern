import Foundation
import LanternPretend
import Testing

@testable import LanternKit

// The overload notification, through the engine on a pretend Mac: plan 07, *Done when*, and its decisions D2 and D8.

/// Sixteen minutes above the limit, from this second on.
private func sixteenMinutes(from start: Double) -> Range<Double> { start..<(start + 960) }

@Test func anOverloadOfSixteenMinutesSendsOneNotificationFiveMinutesAfterItBegan() async throws {
    let trial = try await NoticeTrial(busy: [sixteenMinutes(from: 600)])

    await trial.run(until: 899)
    #expect(await trial.sent == [])
    await trial.run(until: 900)

    #expect(
        await trial.sent == [
            Notice(
                kind: .overload, title: "Overloaded for 5 minutes",
                text: "Load 189 on 10 cores. Heaviest: loom, 112% CPU.",
                target: .peak(
                    DateInterval(start: noticeMorning(600), end: noticeMorning(900))))
        ])
    await trial.run(until: 2_400)
    #expect(await trial.sent.count == 1)
}

@Test func withoutAKnownProcessTheLoadStandsAlone() async throws {
    let trial = try await NoticeTrial(busy: [sixteenMinutes(from: 600)]) {
        $0.processes = PretendReader(nil)
    }

    await trial.run(until: 900)

    #expect(await trial.sent.map(\.text) == ["Load 189 on 10 cores."])
}

/// Just above 13 times the cores.
@Test func aLoadOfOneHundredAndThirtyOneForSixteenMinutesGivesOnePeakAndOneNotification()
    async throws
{
    let trial = try await NoticeTrial(busy: [sixteenMinutes(from: 600)], high: 131)

    await trial.run(until: 899)
    #expect(await trial.sent == [])
    await trial.run(until: 900)
    #expect(await trial.sent.map(\.text) == ["Load 131 on 10 cores. Heaviest: loom, 112% CPU."])
    await trial.run(until: 2_400)

    #expect(await trial.sent.count == 1)
    #expect(try await trial.engine.peaks(over: .day).map(\.load) == [131])
}

/// Just below it: busy, and no more.
@Test func aLoadOfOneHundredAndTwentyNineForAnHourGivesNoPeakAndNoNotification() async throws {
    let trial = try await NoticeTrial(busy: [600..<4_200], high: 129)

    await trial.run(until: 3_000)
    let popover = PopoverContent(await trial.engine.overview, clock: PopoverScene.clock)
    await trial.run(until: 4_200)

    #expect(popover.line == "Busy since 11:10.")
    #expect(await trial.sent == [])
    #expect(try await trial.engine.peaks(over: .day) == [])
}

@Test func anOverloadShorterThanFiveMinutesSendsNone() async throws {
    let trial = try await NoticeTrial(busy: [600..<890, 1_500..<1_790])

    await trial.run(until: 2_400)

    #expect(await trial.sent == [])
}

/// Told at 900. The next peak would be told 30 minutes after that, and the one after it 70.
@Test func aSecondPeakHalfAnHourLaterSendsNoneAndOneSeventyMinutesLaterSendsOne() async throws {
    let trial = try await NoticeTrial(
        busy: [600, 2_400, 4_800].map { sixteenMinutes(from: $0) })

    await trial.run(until: 4_000)
    #expect(await trial.sent.count == 1)
    await trial.run(until: 6_000)

    #expect(await trial.titles == Array(repeating: "Overloaded for 5 minutes", count: 2))
    #expect(
        await trial.sent.last?.target
            == .peak(DateInterval(start: noticeMorning(4_800), end: noticeMorning(5_100))))
}

/// The hour of the first ends while the second goes on: it is told then, with the minutes it has lasted.
@Test func anHourThatEndsInAnotherPeakSendsItLateWithTheTrueNumber() async throws {
    let trial = try await NoticeTrial(busy: [sixteenMinutes(from: 600), 2_400..<6_000])

    await trial.run(until: 4_499)
    #expect(await trial.sent.count == 1)
    await trial.run(until: 4_500)

    #expect(await trial.titles.last == "Overloaded for 35 minutes")
}

@Test func aPeakThatGoesOnPastTheHourSendsNoSecond() async throws {
    let trial = try await NoticeTrial(busy: [600..<9_000])

    await trial.run(until: 9_000)

    #expect(await trial.sent.count == 1)
}

/// The dip is to a busy load, which is read often also on battery: a calm one is read there only five minutes later,
/// and then nobody saw the load above the limit for so long.
@Test(arguments: [true, false])
func aPeakThatGoesOnOverAShortDipAndPastTheHourSendsNoSecond(onMains: Bool) async throws {
    let trial = try await NoticeTrial(
        busy: [600..<3_000, 3_200..<9_000], calm: 80, onMains: onMains)

    await trial.run(until: 9_000)

    #expect(await trial.sent.count == 1)
}

/// The record has a row each minute on mains, and each five minutes on battery. The second engine begins a moment after
/// the first has ended: on battery the last row may then be four minutes old.
@Test(arguments: [(true, 1_000.0), (false, 1_000.0), (false, 1_150.0)])
func aNewStartInTheMiddleOfAToldOverloadSendsNothingAgain(onMains: Bool, end: Double) async throws {
    let busy = [600.0..<9_000]
    let first: (TemporaryFolder, PretendTime)
    do {
        let trial = try await NoticeTrial(busy: busy, onMains: onMains)
        await trial.run(until: end)
        #expect(await trial.sent.count == 1)
        first = (trial.folder, trial.time)
    }

    let second = try await NoticeTrial(busy: busy, in: first.0, time: first.1, onMains: onMains)
    await second.run(until: 9_000)

    #expect(await second.sent == [])
}

/// Told at 900, and started anew at 2000.
@Test func aNewStartWithinTheHourKeepsTheHour() async throws {
    let busy = [600, 2_400, 4_800].map { sixteenMinutes(from: $0) }
    let first: (TemporaryFolder, PretendTime)
    do {
        let trial = try await NoticeTrial(busy: busy)
        await trial.run(until: 2_000)
        first = (trial.folder, trial.time)
    }

    let second = try await NoticeTrial(busy: busy, in: first.0, time: first.1)
    await second.run(until: 4_000)
    #expect(await second.sent == [])
    await second.run(until: 6_000)

    #expect(await second.sent.count == 1)
}

@Test(arguments: [7_200.0, -7_200])
func theClockOnTheWallSetForwardOrBackDoesNotChangeTheHour(seconds: Double) async throws {
    let trial = try await NoticeTrial(
        busy: [600, 2_400, 4_800].map { sixteenMinutes(from: $0) })
    await trial.run(until: 1_800)

    trial.time.setClock(by: seconds)

    await trial.run(until: 4_000)
    #expect(await trial.sent.count == 1)
    await trial.run(until: 6_000)
    #expect(await trial.sent.count == 2)
}

/// The clock was set back while the app did not run: what was sent lies ahead, and counts as sent now.
@Test func afterANewStartADateInTheFutureCountsAsNow() async throws {
    let busy = [600, 2_400, 4_800, 7_200].map { sixteenMinutes(from: $0) }
    let first: (TemporaryFolder, PretendTime)
    do {
        let trial = try await NoticeTrial(busy: busy)
        await trial.run(until: 1_800)
        first = (trial.folder, trial.time)
    }
    first.1.setClock(by: -86_400)

    // The hour begins at this start, at 1800.
    let second = try await NoticeTrial(busy: busy, in: first.0, time: first.1)
    await second.run(until: 5_000)
    #expect(await second.sent == [])
    await second.run(until: 8_000)

    #expect(await second.sent.count == 1)
}

@Test func withoutASenderNothingIsToldAndNothingIsMarkedAsSent() async throws {
    let trial = try await NoticeTrial(busy: [600..<3_000], isTold: false)
    await trial.run(until: 1_200)
    #expect(await trial.sent == [])

    await trial.tellThroughTheCenter()
    await trial.run(until: 1_260)

    #expect(await trial.titles == ["Overloaded for 10 minutes"])
}

/// A sender that does not get it through, a number of times.
private actor FailingSender: NoticeSender {
    private var failures: Int
    private(set) var tried: [Notice] = []

    init(failures: Int) { self.failures = failures }

    func send(_ notice: Notice) -> NoticeAnswer {
        tried.append(notice)
        defer { failures -= 1 }
        return failures > 0 ? .notSent : .sent
    }
}

@Test func aSendingThatFailsIsTriedAgain() async throws {
    let trial = try await NoticeTrial(busy: [600..<3_000], isTold: false)
    let sender = FailingSender(failures: 2)
    await trial.engine.sendNotices(through: sender)

    await trial.run(until: 3_000)

    let tried = await sender.tried
    #expect(tried.count == 3)
    #expect(tried.first?.title == "Overloaded for 5 minutes")
}
