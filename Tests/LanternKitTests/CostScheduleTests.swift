import Foundation
import LanternPretend
import Synchronization
import Testing

@testable import LanternKit

/// A trial on a pretend Mac where the readings have a price in CPU time, and that notes when each was made.
private struct PricedTrial {
    let loads = Times()
    let processes = Times()
    let services = Times()
    let trial: EngineTrial

    /// `other` is what is used beside the readings by then, whatever the schedule is, and `drawing` what the main
    /// thread used by then for what is on screen.
    init(
        time: PretendTime = PretendTime(), aReadingOfServices: Duration = .zero,
        ofProcesses: Duration = .zero, load: @escaping @Sendable (Duration) -> Double = { _ in 1 },
        other: @escaping @Sendable (Duration) -> Duration = { _ in .zero },
        drawing: @escaping @Sendable (Duration) -> Duration = { _ in .zero },
        dearer: @escaping @Sendable (Duration) -> Int = { _ in 1 }
    ) async throws {
        let tools = Spent()
        trial = try await EngineTrial(
            time: time,
            load: { [loads] time in
                loads.add(time)
                return load(time)
            },
            processes: { [processes] time in
                processes.add(time)
                tools.add(ofProcesses * dearer(time))
                return [PretendProgram(id: 20, path: "/opt/acme/bin/loom", cores: 0.5)]
                    .running(at: time)
            },
            changing: { [services] mac in
                mac.systemServices = PretendReader {
                    services.add(time.now.elapsed)
                    tools.add(aReadingOfServices * dearer(time.now.elapsed))
                    return .pretendOfSystem
                }
                mac.cost = PretendReader {
                    let drawn = drawing(time.now.elapsed)
                    return Cost(
                        own: other(time.now.elapsed) + drawn,
                        tools: tools.total,
                        mainThread: drawn, memoryBytes: 0, mostMemoryBytes: 0)
                }
            })
    }

    /// Runs on for so many minutes, and gives how many seconds lay between two readings, each figure once in a row.
    @discardableResult
    func run(minutes: Int) async -> (services: [Double], processes: [Double], loads: [Double]) {
        await trial.run(for: .seconds(minutes * 60))
        return (rests(services.take()), rests(processes.take()), rests(loads.take()))
    }

    /// Runs on for so many minutes, and gives what gave way from one ten minutes to the next.
    func steps(in minutes: Int) async -> [GivingWay?] {
        var steps = [await trial.engine.cost?.givesWay]
        for _ in 0..<minutes / 10 {
            await trial.run(for: .seconds(600))
            let step = await trial.engine.cost?.givesWay
            if step != steps.last { steps.append(step) }
        }
        return steps
    }

    private func rests(_ times: [Double]) -> [Double] {
        zip(times.dropFirst(), times).reduce(into: []) { rests, times in
            let rest = (times.0 - times.1).rounded()
            if rests.last != rest { rests.append(rest) }
        }
    }
}

private let aDay = 24 * 60

/// The CPU time of the tools that have run.
private final class Spent: Sendable {
    private let spent = Mutex(Duration.zero)

    var total: Duration { spent.withLock(\.self) }
    func add(_ time: Duration) { spent.withLock { $0 += time } }
}

/// 0.3 s of the services and 0.2 s of the processes a minute are 0.83% of one core.
@Test func aCostUnderTheLimitChangesNothing() async throws {
    let priced = try await PricedTrial(
        aReadingOfServices: .milliseconds(300), ofProcesses: .milliseconds(200))

    let rests = await priced.run(minutes: aDay)

    #expect(rests == ([60], [60], [60]))
}

/// First the services, then the processes: a step each ten minutes, as long as the last one was not enough.
@Test func aCostAboveTheLimitMakesTheServicesRarerThenTheProcessesAndNeverTheLoad() async throws {
    let priced = try await PricedTrial(
        aReadingOfServices: .seconds(9), ofProcesses: .seconds(3), load: { _ in 80 })

    #expect(await priced.run(minutes: 10) == ([60], [10], [10]))
    #expect(await priced.run(minutes: 10) == ([120], [10], [10]))
    #expect(await priced.run(minutes: 11) == ([300], [10, 20], [10]))
    #expect(await priced.run(minutes: 20) == ([300], [20, 60], [10]))
    // That is all that it gives.
    #expect(await priced.run(minutes: aDay) == ([300], [60], [10]))
}

/// 1.7% of one core, and 0.9% when the services are read each two minutes.
@Test func theScheduleGivesWayNoFurtherThanItHasTo() async throws {
    let priced = try await PricedTrial(
        aReadingOfServices: .milliseconds(900), ofProcesses: .milliseconds(100))

    #expect(await priced.run(minutes: 10) == ([60], [60], [60]))
    // The average is above the limit for hours. What is used now is not.
    #expect(await priced.run(minutes: aDay) == ([120], [60], [60]))
}

/// A look of ten minutes costs 1.8% while it lasts, and next to nothing over a day.
@Test func aShortLookAtTheScreenChangesNothing() async throws {
    let priced = try await PricedTrial(
        aReadingOfServices: .milliseconds(200), ofProcesses: .milliseconds(150))
    await priced.run(minutes: 5)

    await priced.trial.engine.setScreenOpen(true)
    #expect(await priced.run(minutes: 10).services == [60])
    await priced.trial.engine.setScreenOpen(false)

    #expect(await priced.run(minutes: 120).services == [60])
}

/// Here a day is above the limit: the processes give way too, and the load does not.
@Test func aScreenThatStaysOpenAllDayMakesTheScheduleGiveWay() async throws {
    let priced = try await PricedTrial(
        aReadingOfServices: .milliseconds(200), ofProcesses: .milliseconds(150))
    await priced.trial.engine.setScreenOpen(true)

    #expect(await priced.run(minutes: 55) == ([60], [5], [5]))
    #expect(await priced.run(minutes: 4 * 60) == ([60, 120, 300], [5, 20], [5]))
    #expect(await priced.run(minutes: aDay) == ([300], [20], [5]))
}

/// Drawing is on the main thread, and no schedule makes it cheaper: here 5% of one core, for hours on end, with a
/// window open from the start (plan 12, D6).
@Test func hoursOfDrawingStepNothingDown() async throws {
    let priced = try await PricedTrial(
        aReadingOfServices: .milliseconds(100), drawing: { $0 * 0.05 })
    await priced.trial.engine.setScreenOpen(true)

    #expect(await priced.run(minutes: 4 * 60) == ([60], [5], [5]))
    #expect(await priced.trial.engine.cost?.givesWay == nil)
}

/// A window that drew for three hours while the readings were dear. Once it is closed, the way back is the one of the
/// same hours without the drawing.
@Test func theDrawingOfAWindowThatWasClosedHoldsNoWayBackUp() async throws {
    var ways: [[GivingWay?]] = []
    for share in [0.0, 0.5] {
        let priced = try await PricedTrial(
            aReadingOfServices: .milliseconds(200), ofProcesses: .milliseconds(150),
            drawing: { min($0, .seconds(3 * 3_600)) * share })
        await priced.trial.engine.setScreenOpen(true)
        let open = await priced.steps(in: 3 * 60)
        await priced.trial.engine.setScreenOpen(false)
        ways.append(open + [nil] + (await priced.steps(in: aDay)))
    }

    #expect(ways[0] == ways[1])
}

/// A build of three hours, at 1.8% of one core. A calm hour is at 0.6% or less.
@Test func whenThereIsRoomAgainTheScheduleComesBackAStepAtATime() async throws {
    let priced = try await PricedTrial(
        aReadingOfServices: .milliseconds(200), ofProcesses: .milliseconds(150),
        load: { $0 < .seconds(3 * 3_600) ? 80 : 1 })

    let ways = Limits.givingWay
    #expect(await priced.steps(in: 3 * 60) == [nil, ways[0], ways[1], ways[2]])
    #expect(await priced.steps(in: aDay) == [ways[2], ways[1], ways[0], nil])
    await priced.run(minutes: 10)
    #expect(await priced.run(minutes: 60) == ([60], [60], [60]))
}

/// Half an hour at 2%, and next to nothing after it. The average is low enough after 140 minutes: each step back then
/// has an hour to show what it costs.
@Test func theWayBackTakesAnHourAStep() async throws {
    let priced = try await PricedTrial(
        aReadingOfServices: .milliseconds(200), other: { min($0, .seconds(1_800)) * 0.02 })
    let ways = Limits.givingWay

    #expect(await priced.steps(in: 40) == [nil, ways[0], ways[1], ways[2]])
    #expect(await priced.steps(in: 150) == [ways[2], ways[1]])
    #expect(await priced.steps(in: 50) == [ways[1], ways[0]])
    #expect(await priced.steps(in: 30) == [ways[0], nil])
}

/// Two days of builds, and then a day without.
@Test func whatWasUsedMoreThanADayAgoDoesNotCount() async throws {
    let priced = try await PricedTrial(other: { min($0, .seconds(2 * 86_400)) * 0.02 })
    #expect(await priced.steps(in: 2 * aDay).last == Limits.givingWay.last)

    #expect(await priced.steps(in: aDay + 4 * 60).last == .some(nil))
}

/// Builds that come and go: an hour each, and an hour of rest.
@Test func theScheduleDoesNotSwingToAndFro() async throws {
    let priced = try await PricedTrial(
        aReadingOfServices: .milliseconds(200), ofProcesses: .milliseconds(150),
        load: { Int($0 / .seconds(3_600)).isMultiple(of: 2) ? 80 : 1 })

    #expect(await priced.steps(in: 2 * aDay).count <= 4)
}

@Test(.timeLimit(.minutes(2))) func theEngineSaysWhatItCostsAndWhatGivesWay() async throws {
    let priced = try await PricedTrial(aReadingOfServices: .milliseconds(900))
    #expect(await priced.trial.engine.cost == nil)
    let early = await priced.trial.told(in: .seconds(540))
    #expect(await priced.trial.engine.cost == nil)
    #expect(!early.contains { if case .givesWay = $0 { true } else { false } })

    let told = await priced.trial.told(in: .seconds(60))

    let cost = try #require(await priced.trial.engine.cost)
    #expect(abs(cost.overADay - 11 * 0.9 / 600) < 0.0001)
    #expect(cost.givesWay == Limits.givingWay[0])
    #expect(told.last == .givesWay(Limits.givingWay[0]))
}

/// The night is no time in which it cost little.
@Test func aSleepDoesNotMakeTheCostLower() async throws {
    let time = PretendTime(asleep: [.seconds(301) ..< .seconds(40_000)])
    let priced = try await PricedTrial(time: time, aReadingOfServices: .milliseconds(900))

    #expect(await priced.steps(in: 13 * 60).count == 2)
}

@Test func aCostThatIsNotKnownChangesNothing() async throws {
    let trial = try await EngineTrial(changing: { $0.cost = PretendReader(nil) })
    await trial.run(for: .seconds(7_200))

    #expect(await trial.engine.cost == nil)
    #expect(try await trial.minutes().count == 120)
}

/// A row is worth as much as before: the processes are read at its end, whatever gives way.
@Test func aRowStillHasTheProcessesOfItsWholeMinute() async throws {
    let priced = try await PricedTrial(ofProcesses: .seconds(3), load: { _ in 80 })
    await priced.run(minutes: 60)
    #expect(await priced.trial.engine.cost?.givesWay == Limits.givingWay.last)

    let end = priced.trial.time.now.date
    let last = try await priced.trial.engine.processes(
        in: DateInterval(start: end - 60, end: end))
    #expect(last.map(\.cpuTime) == [.seconds(30)])
    #expect(last.map(\.over) == [.seconds(60)])
}

// A Mac that is busy for a whole day (plan 12, row 8): the load and `ps` are read each ten seconds all of it (D7).
// The costs are those of the Mac pass: a `ps` has 33 ms of CPU (`docs/sources.md`), and the engine alone cost 0.44% of
// one core, 0.34% of it its tools and 0.10% its own (`docs/mac-pass.md`). A reading of the services is the rest of the
// tools of a minute.
private let aPs = Duration.milliseconds(33)
private let theServices = Duration.milliseconds(171)
private let itsOwn: @Sendable (Duration) -> Duration = { $0 * 0.001 }

/// 0.72% of one core: under the limit, and all is read as on any busy Mac.
@Test func aBusyDayAtTheCostsOfTheMacPassStaysUnderTheLimit() async throws {
    let priced = try await PricedTrial(
        aReadingOfServices: theServices, ofProcesses: aPs, load: { _ in 80 }, other: itsOwn)

    #expect(await priced.run(minutes: aDay) == ([60], [10], [10]))
    #expect(await priced.trial.engine.cost?.givesWay == nil)
}

/// A Mac in such trouble may well take longer for each tool, which the Mac pass did not measure: here three times as
/// long while it is busy. The services give way first, twice, and then the processes. The load is read to the end. The
/// day after is calm, and the way back is taken to the last step.
@Test func aBusyDayWithDearToolsGivesWayInItsOrderAndComesBack() async throws {
    let busy = Duration.seconds(86_400)
    let priced = try await PricedTrial(
        aReadingOfServices: theServices, ofProcesses: aPs, load: { $0 < busy ? 80 : 1 },
        other: itsOwn, dearer: { $0 < busy ? 3 : 1 })
    let ways = Limits.givingWay

    #expect(await priced.steps(in: 3 * 60) == [nil, ways[0], ways[1], ways[2]])
    // Over the whole day, the load is read each ten seconds and no rarer.
    #expect(await priced.run(minutes: aDay - 3 * 60) == ([60, 120, 300], [10, 20], [10]))

    #expect(await priced.steps(in: aDay) == [ways[2], ways[1], ways[0], nil])
    await priced.run(minutes: 10)
    #expect(await priced.run(minutes: 60) == ([60], [60], [60]))
}

/// Failed starts between readings that lie further apart are not counted.
@Test func theServicesAreAlwaysReadWellWithinTheTimeOfACrashLoop() {
    for step in Limits.givingWay { #expect(step.services * 2 <= Limits.crashLoopTime) }
}
