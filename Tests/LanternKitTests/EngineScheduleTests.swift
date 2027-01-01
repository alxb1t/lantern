import Foundation
import LanternKit
import LanternPretend
import Testing

/// A trial that notes when the load and the processes were read.
private struct ScheduleTrial {
    let loads = Times()
    let processes = Times()
    let trial: EngineTrial

    init(
        time: PretendTime = PretendTime(),
        load: @escaping @Sendable (Duration) -> Double = { _ in 1 },
        onMains: @escaping @Sendable (Duration) -> Bool = { _ in true }
    ) async throws {
        trial = try await EngineTrial(
            time: time,
            load: { [loads] time in
                loads.add(time)
                return load(time)
            }, onMains: onMains,
            processes: { [processes] time in
                processes.add(time)
                return []
            })
    }

    /// Runs on, and gives when the load was read, which is when the processes were.
    func readings(in duration: Duration) async -> [Double] {
        await trial.run(for: duration)
        let times = loads.take()
        #expect(processes.take() == times)
        return times
    }

    func rows() async throws -> [ClosedRange<Double>] {
        try await trial.minutes().map(trial.seconds)
    }
}

@Test func onMainsTheMacIsReadEachMinute() async throws {
    let schedule = try await ScheduleTrial()

    #expect(await schedule.readings(in: .seconds(200)) == [0, 60, 120, 180])
    #expect(try await schedule.rows() == [0...60, 60...120, 120...180])
}

/// The engine begins some time after its clock. One wake a minute does all, not one for each errand.
@Test func allThatIsDueInAMinuteIsDoneAtOnce() async throws {
    let time = PretendTime()
    time.pass(.milliseconds(250))
    let schedule = try await ScheduleTrial(time: time)

    #expect(await schedule.readings(in: .seconds(200)) == [0.25, 60.25, 120.25, 180.25])
}

/// macOS wakes the engine a little later than it asked for. The next reading is not later for that.
@Test func aLateReadingDoesNotMoveTheNextOnes() async throws {
    let schedule = try await ScheduleTrial(time: PretendTime(late: .seconds(4)))

    #expect(await schedule.readings(in: .seconds(200)) == [0, 64, 124, 184])
}

@Test func onBatteryItIsReadEachFiveMinutes() async throws {
    let schedule = try await ScheduleTrial(onMains: { _ in false })

    #expect(await schedule.readings(in: .seconds(900)) == [0, 300, 600, 900])
    #expect(try await schedule.rows() == [0...300, 300...600, 600...900])
}

@Test func pullingThePlugChangesTheScheduleAtTheNextReading() async throws {
    let schedule = try await ScheduleTrial(onMains: {
        !(.seconds(100)..<(.seconds(500))).contains($0)
    })

    #expect(
        await schedule.readings(in: .seconds(840)) == [0, 60, 120, 420, 720, 780, 840])
    #expect(
        try await schedule.rows() == [
            0...60, 60...120, 120...420, 420...720, 720...780, 780...840,
        ])
}

/// On 10 cores, on mains and with nothing open: the reading follows `busy`, which begins at 60 (plan 10, D4).
@Test(
    arguments: [(20.0, [0, 60, 120]), (60, [0, 10, 20, 30, 40, 50, 60])] as [(Double, [Double])])
func aLoadOfTwentyIsReadEachMinuteAndOneOfSixtyEachTenSeconds(load: Double, readings: [Double])
    async throws
{
    let schedule = try await ScheduleTrial(load: { _ in load })

    let read = await schedule.readings(in: .seconds(130))

    #expect(Array(read.prefix(readings.count)) == readings)
    #expect(read.count == (load == 60 ? 14 : 3))
}

/// On 10 cores the load is busy from 60.
@Test func whileTheLoadIsBusyTheMacIsReadEachTenSeconds() async throws {
    let schedule = try await ScheduleTrial(load: {
        (.seconds(60)..<(.seconds(85))).contains($0) ? 60 : 59.9
    })

    #expect(
        await schedule.readings(in: .seconds(180))
            == [0, 60, 70, 80, 90, 120, 180])
    #expect(try await schedule.rows() == [0...60, 60...120, 120...180])
}

@Test func aBusyLoadIsFollowedOnBatteryToo() async throws {
    let schedule = try await ScheduleTrial(
        load: { $0 < .seconds(20) ? 90 : 1 }, onMains: { _ in false })

    #expect(await schedule.readings(in: .seconds(600)) == [0, 10, 20, 300, 600])
    #expect(try await schedule.rows() == [0...300, 300...600])
}

@Test func anOpenScreenIsGivenAReadingAtOnceAndThenEachFiveSeconds() async throws {
    let schedule = try await ScheduleTrial()
    #expect(await schedule.readings(in: .seconds(47)) == [0])

    await schedule.trial.engine.setScreenOpen(true)
    #expect(await schedule.readings(in: .seconds(16)) == [47, 52, 57, 60])

    await schedule.trial.engine.setScreenOpen(false)
    #expect(await schedule.readings(in: .seconds(60)) == [120])
    #expect(try await schedule.rows() == [0...60, 60...120])
}

/// The popover and the window can be open at the same time, and close in any order.
@Test func theReadingsStayCloseUntilTheLastScreenIsClosed() async throws {
    let schedule = try await ScheduleTrial()
    let engine = schedule.trial.engine
    _ = await schedule.readings(in: .seconds(41))

    await engine.setScreenOpen(true)
    await engine.setScreenOpen(true)
    await engine.setScreenOpen(false)
    #expect(await schedule.readings(in: .seconds(6)) == [41, 46])

    await engine.setScreenOpen(false)
    #expect(await schedule.readings(in: .seconds(14)) == [60])
}

@Test func onBatteryAnOpenScreenShowsWhatWasReadLast() async throws {
    let schedule = try await ScheduleTrial(onMains: { _ in false })
    _ = await schedule.readings(in: .seconds(1))

    await schedule.trial.engine.setScreenOpen(true)

    #expect(await schedule.readings(in: .seconds(599)) == [300, 600])
}

/// On battery the load is read each five minutes, and a screen may open long before the next one.
@Test func aScreenThatOpensSeesThatThePlugIsIn() async throws {
    let schedule = try await ScheduleTrial(onMains: { $0 >= .seconds(330) })
    #expect(await schedule.readings(in: .seconds(340)) == [0, 300])

    await schedule.trial.engine.setScreenOpen(true)

    #expect(await schedule.readings(in: .seconds(11)) == [340, 345, 350])
    #expect(await schedule.trial.engine.now?.isOnMains == true)
}

@Test(.timeLimit(.minutes(2))) func anOpenScreenSeesThePlugGoInAndOut() async throws {
    let schedule = try await ScheduleTrial(onMains: {
        (.seconds(133)..<(.seconds(146))).contains($0)
    })
    #expect(await schedule.readings(in: .seconds(100)) == [0])
    await schedule.trial.engine.setScreenOpen(true)

    // Looked at each five seconds. The load is read only while the plug is in, and once as it goes out.
    let told = await schedule.trial.told(in: .seconds(60))

    #expect(schedule.loads.take() == [135, 140, 145, 150])
    #expect(told.count { $0 == .power } == 2)
    #expect(await schedule.trial.engine.now?.isOnMains == false)
}

/// A time that stands still, and a wait that ends only when it is cut short.
final class StandingTime: EngineTime {
    let (waits, wait) = AsyncStream.makeStream(of: Duration.self)
    let now = Moment(date: .now, elapsed: .seconds(100), awake: .seconds(100))

    func wait(until elapsed: Duration, tolerance: Duration) async throws {
        wait.yield(elapsed)
        try await Task.sleep(for: .seconds(1_000_000))
    }
}

@Test(.timeLimit(.minutes(2)))
func aScreenThatOpensCutsTheWaitShort() async throws {
    let time = StandingTime()
    let folder = try TemporaryFolder()
    let engine = try Engine(mac: .pretend(), folder: folder.url, time: time)
    let run = Task { await engine.run() }
    var waits = time.waits.makeAsyncIterator()
    // The first wait is the one for the health, ten seconds after the first tick.
    #expect(await waits.next() == .seconds(110))

    await engine.setScreenOpen(true)
    #expect(await waits.next() == .seconds(105))

    run.cancel()
    await run.value
}

/// Time in which nobody read, as when the engine was held up: no row can stand for it.
@Test func aLongTimeWithoutAReadingLeavesNoRow() async throws {
    let trial = try await EngineTrial(processes: { time in
        [PretendProgram(id: 20, path: "/opt/acme/bin/loom", cores: 0.5)].running(at: time)
    })
    await trial.run(for: .seconds(60))

    trial.time.pass(.seconds(3_600))
    await trial.run(for: .seconds(1))
    #expect(await trial.engine.now?.processes == [])
    await trial.run(for: .seconds(59))

    #expect(try await trial.minutes().map(trial.seconds) == [0...60, 3_660...3_720])
    #expect(try await trial.engine.cpuTime(over: .day).map(\.cpuTime) == [.seconds(60)])
}
