import Foundation
import LanternPretend
import Testing

@testable import LanternKit

// A wake starts no tool at once (plan 12, D8): a Mac may be woken in the background every quarter of a minute, and
// sleeps again before a reading of the services is over.

/// A trial on a Mac that sleeps in these stretches, given in seconds, that notes when it was read.
private struct WokenTrial {
    let power = Times()
    let loads = Times()
    let processes = Times()
    /// Each question of the services: the two lists of jobs, and the print of one.
    let services = Times()
    /// Each question of the battery and the drive, which go to `system_profiler`.
    let profiler = Times()
    let trial: EngineTrial

    init(asleep: [Range<Double>], onMains: Bool = true) async throws {
        let time = PretendTime(
            asleep: asleep.map { .seconds($0.lowerBound) ..< .seconds($0.upperBound) })
        trial = try await EngineTrial(
            time: time,
            load: { [loads] time in
                loads.add(time)
                return 2
            },
            processes: { [processes] time in
                processes.add(time)
                return []
            },
            changing: { [power, services, profiler] mac in
                mac.power = PretendReader {
                    power.add(time.now.elapsed)
                    return Power(isOnMains: onMains, charge: 70)
                }
                mac.userServices = PretendReader {
                    services.add(time.now.elapsed)
                    return .pretendOfUser
                }
                mac.systemServices = PretendReader {
                    services.add(time.now.elapsed)
                    return .pretendOfSystem
                }
                mac.battery = PretendReader {
                    profiler.add(time.now.elapsed)
                    return .pretend
                }
                mac.drive = PretendReader {
                    profiler.add(time.now.elapsed)
                    return .pretend
                }
                mac.serviceDetail = PretendServiceDetailReader { _, _ in
                    services.add(time.now.elapsed)
                    return .pretend
                }
            })
    }

    /// When the tool was asked since the last time that this was asked for, each time once.
    func profilerAsked() -> [Double] {
        profiler.take().reduce(into: []) { if $0.last != $1 { $0.append($1) } }
    }

    /// Runs on until so many seconds after the start, and gives when each was read in that time, each time once.
    func run(until end: Double) async -> (
        power: [Double], loads: [Double], processes: [Double], services: [Double]
    ) {
        await trial.run(for: .seconds(end) - trial.time.now.elapsed)
        func once(_ times: Times) -> [Double] {
            times.take().reduce(into: []) { if $0.last != $1 { $0.append($1) } }
        }
        return (once(power), once(loads), once(processes), once(services))
    }
}

@Test func atTheStartNothingHoldsTheServicesUp() async throws {
    let woken = try await WokenTrial(asleep: [])

    #expect(await woken.run(until: 1).services == [0])
}

@Test func afterASleepTheServicesAreReadAQuarterOfAMinuteLater() async throws {
    let woken = try await WokenTrial(asleep: [600..<900])
    _ = await woken.run(until: 599)

    let read = await woken.run(until: 980)

    #expect(read.power == [900, 960])
    #expect(read.loads == [900, 960])
    // The row of the minute needs the processes.
    #expect(read.processes == [900, 960])
    #expect(read.services == [915, 975])
}

@Test func aWakeThatIsOverBeforeThenStartsNoToolOfTheServices() async throws {
    let woken = try await WokenTrial(asleep: [600..<900, 910..<1_200])
    _ = await woken.run(until: 599)

    let read = await woken.run(until: 1_220)

    #expect(read.loads == [900, 1_200])
    #expect(read.services == [1_215])
}

@Test func onBatteryAWakeStartsNoToolOfTheProcessesEither() async throws {
    let woken = try await WokenTrial(asleep: [700..<1_000, 1_010..<1_300], onMains: false)
    _ = await woken.run(until: 699)

    let read = await woken.run(until: 1_610)

    #expect(read.loads == [1_000, 1_300, 1_600])
    #expect(read.processes == [1_315, 1_600])
    #expect(read.services == [1_315])
}

/// Half a day asleep, into the next day: the battery and the drive are to be asked again, but not at the wake itself.
@Test func afterASleepNoToolOfTheHealthStartsForAQuarterOfAMinute() async throws {
    let woken = try await WokenTrial(asleep: [600..<47_400], onMains: false)
    _ = await woken.run(until: 599)
    #expect(woken.profilerAsked() == [10])

    _ = await woken.run(until: 47_420)

    #expect(woken.profilerAsked() == [47_415])
}

@Test func aWakeThatIsOverBeforeThenStartsNoToolOfTheHealth() async throws {
    let woken = try await WokenTrial(asleep: [600..<47_400, 47_410..<48_000], onMains: false)
    _ = await woken.run(until: 599)
    _ = woken.profilerAsked()

    _ = await woken.run(until: 48_020)

    // The wake that was over used up no try of the day.
    #expect(woken.profilerAsked() == [48_015])
}

/// The health is not put off by a wake when its time is later than that.
@Test func aShortSleepDoesNotMoveTheTimeOfTheHealth() async throws {
    let time = Times()
    let trial = try await EngineTrial(
        time: PretendTime(asleep: [.seconds(600) ..< .seconds(900)]),
        changing: { mac in
            mac.crashes = PretendReader {
                time.add(.zero)
                return nil
            }
        })
    await trial.run(for: .seconds(1_800))
    #expect(time.take().count == 1)
    await trial.run(for: .seconds(3_620) - trial.time.now.elapsed)
    #expect(time.take().count == 1)
}
