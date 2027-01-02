import Foundation
import LanternPretend
import Synchronization
import Testing

@testable import LanternKit

/// A service of the pretend Mac at one moment.
private func service(
    _ label: String, _ domain: ServiceDomain = .user(501), id: Int32? = nil,
    lastExit: LastExit = .code(0)
) -> Service {
    Service(
        label: label, domain: domain, processID: id, lastExit: lastExit,
        program: "/opt/acme/bin/loom", arguments: ["/opt/acme/bin/loom"], startsOnDemand: nil)
}

/// What launchd says of one that is not Apple's.
private func detail(
    runs: Int?, isRunning: Bool = false, lastExit: LastExit = .code(0),
    in file: String = "/Library/LaunchAgents/com.acme.plist"
) -> ServiceDetail {
    ServiceDetail(
        definition: file, state: isRunning ? "running" : "not running", program: nil, runs: runs,
        lastExit: lastExit)
}

/// The services of a pretend Mac, each by the minutes since the trial began.
private struct Services {
    var user: @Sendable (Int) -> [Service]? = { _ in [] }
    var system: @Sendable (Int) -> [Service]? = { _ in [] }
    var detail: @Sendable (Int, String, ServiceDomain) -> ServiceDetail? = { _, _, _ in nil }

    func trial(
        in folder: TemporaryFolder? = nil, time: PretendTime = PretendTime(), onMains: Bool = true
    ) async throws -> EngineTrial {
        let minute: @Sendable () -> Int = { Int(time.now.elapsed / .seconds(60)) }
        return try await EngineTrial(
            in: folder, time: time, onMains: { _ in onMains },
            changing: { mac in
                mac.userServices = PretendReader { user(minute()) }
                mac.systemServices = PretendReader { system(minute()) }
                mac.serviceDetail = PretendServiceDetailReader { detail(minute(), $0, $1) }
            })
    }
}

extension EngineTrial {
    /// Runs on, and gives the state of one service after each minute.
    fileprivate func states(of label: String, minutes: Int) async -> [ServiceState?] {
        var states: [ServiceState?] = []
        for _ in 0..<minutes {
            await run(for: .seconds(60))
            states.append(await service(label)?.state)
        }
        return states
    }

    fileprivate func service(_ label: String) async -> KnownService? {
        await engine.services?.first { $0.id.label == label }
    }
}

@Test func aServiceThatFailsOnEachRunIsFailing() async throws {
    // It runs once an hour, and fails.
    let trial = try await Services(
        user: { _ in [service("com.acme.loom", lastExit: .code(1))] },
        detail: { minute, _, _ in detail(runs: 3 + minute / 60, lastExit: .code(1)) }
    ).trial()

    #expect(await trial.states(of: "com.acme.loom", minutes: 180).allSatisfy { $0 == .failing })

    let loom = try #require(await trial.service("com.acme.loom"))
    #expect(loom.lastExit == .code(1))
    #expect(loom.runs == 6)
    #expect(!loom.isApples)
    #expect(loom.definition == "/Library/LaunchAgents/com.acme.plist")
    #expect(loom.since == trial.time.now.date - 180 * 60)
    #expect(await trial.engine.overview.status(of: .hogs) == .watch)
}

@Test func fiveFailedStartsInTenMinutesAreACrashLoop() async throws {
    // One failed start each two minutes, for a quarter of an hour. Then it starts no more.
    let trial = try await Services(
        user: { _ in [service("com.acme.loom", lastExit: .code(1))] },
        detail: { minute, _, _ in detail(runs: 7 + min(minute, 15) / 2, lastExit: .code(1)) }
    ).trial()

    // The fifth is seen in minute 10. The last is that of minute 14, and four are left after minute 15.
    let states = await trial.states(of: "com.acme.loom", minutes: 20)

    #expect(states[..<9].allSatisfy { $0 == .failing })
    #expect(states[9..<15].allSatisfy { $0 == .crashLooping })
    #expect(states[15...].allSatisfy { $0 == .failing })
}

@Test func fourFailedStartsInTenMinutesAreNoCrashLoop() async throws {
    let trial = try await Services(
        user: { _ in [service("com.acme.loom", lastExit: .code(1))] },
        detail: { minute, _, _ in detail(runs: minute / 60 * 4, lastExit: .code(1)) }
    ).trial()

    #expect(await trial.states(of: "com.acme.loom", minutes: 125).allSatisfy { $0 == .failing })
}

/// It is seen running at each reading, for launchd starts it again at once.
@Test func aCrashLoopIsOneWhileTheServiceRunsToo() async throws {
    let trial = try await Services(
        system: { [service("com.acme.loomd", .system, id: Int32(400 + $0), lastExit: .code(1))] },
        detail: { minute, _, _ in
            detail(runs: 9 + minute * 6, isRunning: true, lastExit: .code(1))
        }
    ).trial()

    #expect(await trial.states(of: "com.acme.loomd", minutes: 2) == [.crashLooping, .crashLooping])
    #expect(await trial.engine.overview.status(of: .hogs) == .warn)
}

/// A service can write a second line of how its last run ended into its print, which then says nothing of that. The
/// list of launchd still does.
@Test func aPrintThatDoesNotSayHowARunEndedHidesNoCrashLoop() async throws {
    let trial = try await Services(
        system: { [service("com.acme.loomd", .system, id: Int32(400 + $0), lastExit: .code(1))] },
        detail: { minute, _, _ in
            ServiceDetail(
                definition: "/Library/LaunchDaemons/com.acme.plist", state: "running", program: nil,
                runs: 9 + minute * 6, lastExit: nil)
        }
    ).trial()

    #expect(await trial.states(of: "com.acme.loomd", minutes: 2) == [.crashLooping, .crashLooping])
}

/// It failed once, long ago. What counts now are the runs that end, and those end well.
@Test func aServiceThatStartsAndEndsWellOftenIsNoCrashLoop() async throws {
    let trial = try await Services(
        user: { _ in [service("com.acme.loom", lastExit: .code(0))] },
        detail: { minute, _, _ in detail(runs: 100 + minute * 6) }
    ).trial()

    #expect(await trial.states(of: "com.acme.loom", minutes: 5).allSatisfy { $0 == .idle })
}

/// The run that goes on is a start, and nobody can say yet how it ends.
@Test func aRunThatGoesOnIsNoFailedStart() async throws {
    let trial = try await Services(
        user: { [service("com.acme.loom", id: $0 < 5 ? nil : 412, lastExit: .code(1))] },
        detail: { minute, _, _ in
            detail(
                runs: minute < 5 ? 1 + min(minute, 4) : 6, isRunning: minute >= 5,
                lastExit: .code(1))
        }
    ).trial()

    let states = await trial.states(of: "com.acme.loom", minutes: 8)
    #expect(
        states == [.failing, .failing, .failing, .failing] + Array(repeating: .running, count: 4))
}

/// The count of a print begins anew when the service is taken away and put back.
@Test func aCountThatBeginsAnewIsNoFailedStart() async throws {
    let trial = try await Services(
        user: { _ in [service("com.acme.loom", lastExit: .code(1))] },
        detail: { minute, _, _ in detail(runs: minute < 3 ? 50 : 7, lastExit: .code(1)) }
    ).trial()

    #expect(await trial.states(of: "com.acme.loom", minutes: 5).allSatisfy { $0 == .failing })
    #expect(await trial.service("com.acme.loom")?.runs == 7)
}

@Test func anIdleServiceOfApplesThatSignal9EndedIsIdle() async throws {
    let trial = try await Services(system: { _ in
        [
            service("com.apple.shuttled", .system, lastExit: .signal(9)),
            service("com.apple.spindled", .system, id: 77, lastExit: .signal(9)),
        ]
    }).trial()

    await trial.run(for: .seconds(1))

    #expect(await trial.service("com.apple.shuttled")?.state == .idle)
    #expect(await trial.service("com.apple.spindled")?.state == .running)
    #expect(await trial.service("com.apple.spindled")?.isApples == true)
    #expect(await trial.engine.overview.status(of: .hogs) == .ok)
}

/// Apple's own end with an error in the usual course, as the loader of a firmware that has nothing to load. Its exit
/// is said, and it has no mark. One with a label of Apple's that the system does not define is a service as any other.
@Test func aServiceOfApplesThatEndedWithAnErrorIsIdleAndOneThatOnlyHasItsLabelIsFailing()
    async throws
{
    let trial = try await Services(
        system: { _ in
            [
                service("com.apple.shuttled", .system, lastExit: .code(1)),
                service("com.apple.spindled", .system, lastExit: .code(1)),
            ]
        },
        detail: { _, label, _ in
            let folder = label == "com.apple.shuttled" ? "/System/Library" : "/Library"
            return detail(runs: 1, lastExit: .code(1), in: "\(folder)/LaunchDaemons/\(label).plist")
        }
    ).trial()

    await trial.run(for: .seconds(1))

    let shuttled = try #require(await trial.service("com.apple.shuttled"))
    #expect(shuttled.isApples)
    #expect(shuttled.state == .idle)
    #expect(shuttled.lastExit == .code(1))
    let spindled = try #require(await trial.service("com.apple.spindled"))
    #expect(!spindled.isApples)
    #expect(spindled.state == .failing)
    #expect(await trial.engine.services?.headline == "2 services, 1 failing")
}

/// Its run count is not read. A new process number after a failed exit is a failed start.
@Test func aServiceOfApplesThatStartsAnewFiveTimesAfterAFailedExitIsCrashLooping() async throws {
    let asked = Counter()
    let trial = try await Services(
        system: { minute in
            [
                service(
                    "com.apple.shuttled", .system, id: Int32(400 + min(minute, 10) / 2),
                    lastExit: .code(1)),
                // Another starts as often, and each run of it ends well.
                service("com.apple.spindled", .system, id: Int32(600 + minute)),
            ]
        },
        detail: { _, label, _ in
            asked.add()
            return detail(runs: 3, in: "/System/Library/LaunchDaemons/\(label).plist")
        }
    ).trial()

    #expect(await trial.states(of: "com.apple.shuttled", minutes: 9).last == .running)
    #expect(await trial.states(of: "com.apple.shuttled", minutes: 1) == [.crashLooping])
    // The first of the five was at minute 2.
    #expect(
        await trial.states(of: "com.apple.shuttled", minutes: 3)
            == [.crashLooping, .running, .running])
    #expect(await trial.service("com.apple.spindled")?.state == .running)
    // Each was printed once, to see that the system defines it.
    #expect(asked.value == 2)
}

/// What says who made a service is the place of the file that defines it. It is asked for once.
@Test func aServiceDefinedByTheSystemIsApplesWhateverItsName() async throws {
    let asked = Counter()
    let trial = try await Services(
        user: { _ in [service("com.openssh.ssh-agent"), service("com.acme.loom")] },
        detail: { _, label, _ in
            guard label == "com.openssh.ssh-agent" else { return detail(runs: 1) }
            asked.add()
            return detail(runs: 0, in: "/System/Library/LaunchAgents/com.openssh.ssh-agent.plist")
        }
    ).trial()

    await trial.run(for: .seconds(300))

    let agent = try #require(await trial.service("com.openssh.ssh-agent"))
    #expect(agent.isApples)
    #expect(agent.definition == "/System/Library/LaunchAgents/com.openssh.ssh-agent.plist")
    #expect(await trial.service("com.acme.loom")?.isApples == false)
    #expect(asked.value == 1)
}

/// It is printed once, so its run count is not known: a new process number after a failed exit tells here too.
@Test func aServiceOfApplesWithAnotherLabelCanBeCrashLooping() async throws {
    let trial = try await Services(
        user: { minute in
            [
                service(
                    "com.openssh.ssh-agent", id: Int32(400 + minute),
                    lastExit: minute < 6 ? .code(1) : .code(0))
            ]
        },
        detail: { _, _, _ in
            detail(
                runs: 1, isRunning: true, lastExit: .never,
                in: "/System/Library/LaunchAgents/com.openssh.ssh-agent.plist")
        }
    ).trial()

    let states = await trial.states(of: "com.openssh.ssh-agent", minutes: 6)
    #expect(states[..<4].allSatisfy { $0 == .running })
    #expect(states[4...].allSatisfy { $0 == .crashLooping })
    // Nor does what the one print said of the last run stand for those after it.
    #expect(await trial.service("com.openssh.ssh-agent")?.lastExit == .code(0))
}

/// The dictionaries say exit code 0 also of a service whose first run has not ended.
@Test func aServiceThatNeverEndedSaysSo() async throws {
    let trial = try await Services(
        user: { _ in [service("com.acme.loom", id: 412)] },
        detail: { _, _, _ in detail(runs: 1, isRunning: true, lastExit: .never) }
    ).trial()

    await trial.run(for: .seconds(1))

    #expect(await trial.service("com.acme.loom")?.lastExit == .never)
}

@Test func oneLabelInTwoDomainsIsTwoServices() async throws {
    let trial = try await Services(
        user: { _ in
            [
                service("com.acme.loom", .user(501), lastExit: .code(1)),
                service("com.acme.loom", .background(501), id: 412),
            ]
        },
        system: { _ in [service("com.acme.loom", .system)] },
        detail: { _, _, domain in detail(runs: domain == .system ? 3 : 5, lastExit: .code(1)) }
    ).trial()

    await trial.run(for: .seconds(61))

    let services = try #require(await trial.engine.services)
    #expect(services.map(\.id.label) == ["com.acme.loom", "com.acme.loom", "com.acme.loom"])
    #expect(
        Dictionary(uniqueKeysWithValues: services.map { ($0.id.domain, $0.state) })
            == [.user(501): .failing, .background(501): .running, .system: .idle])
    #expect(services.first { $0.id.domain == .system }?.runs == 3)
}

/// Nobody can say how the ten minutes lie in a time that nobody saw.
@Test func whatFailedInASleepIsNoCrashLoop() async throws {
    let trial = try await Services(
        user: { _ in [service("com.acme.loom", lastExit: .code(1))] },
        // Awake it starts no more: all its starts lie in the sleep.
        detail: { minute, _, _ in detail(runs: minute < 5 ? 1 : 40, lastExit: .code(1)) }
    ).trial(time: PretendTime(asleep: [.seconds(130) ..< .seconds(400)]))

    #expect(await trial.states(of: "com.acme.loom", minutes: 10).allSatisfy { $0 == .failing })
}

/// The print at the wake fails. The next one shows the runs of the sleep all the same.
@Test func whatFailedInASleepIsNoCrashLoopWhenTheFirstPrintFailsToo() async throws {
    let trial = try await Services(
        user: { _ in [service("com.acme.loom", lastExit: .code(1))] },
        detail: { minute, _, _ in
            minute == 62 ? nil : detail(runs: minute < 62 ? 10 : 18, lastExit: .code(1))
        }
    ).trial(time: PretendTime(asleep: [.seconds(130) ..< .seconds(3_730)]))
    await trial.run(for: .seconds(3_730))
    #expect(await trial.service("com.acme.loom")?.runs == 10)

    #expect(await trial.states(of: "com.acme.loom", minutes: 5).allSatisfy { $0 == .failing })
    #expect(await trial.service("com.acme.loom")?.runs == 18)
}

@Test func onBatteryTheServicesAreReadEachFiveMinutes() async throws {
    let asked = Counter()
    let trial = try await Services(user: { _ in
        asked.add()
        return []
    }).trial(onMains: false)

    await trial.run(for: .seconds(1_500))

    #expect(asked.value == 6)
}

@Test func aServiceComesAndGoes() async throws {
    let trial = try await Services(
        user: { minute in
            [service("com.acme.loom")]
                + ((2..<5).contains(minute) || minute > 7 ? [service("com.acme.weaver")] : [])
        }
    ).trial()

    let states = await trial.states(of: "com.acme.weaver", minutes: 9)
    #expect(states == [nil, .idle, .idle, .idle, nil, nil, nil, .idle, .idle])
    // It is new when it comes back: nobody knows what it did.
    #expect(await trial.service("com.acme.weaver")?.since == trial.time.now.date - 60)
    #expect(await trial.service("com.acme.loom")?.since == trial.time.now.date - 540)
}

/// A list that macOS does not give is no list without services.
@Test func aListThatIsNotGivenTakesNoServiceAway() async throws {
    let trial = try await Services(
        user: { $0 == 2 ? nil : [service("com.acme.loom")] },
        system: { $0 < 2 ? nil : [service("com.acme.loomd", .system)] }
    ).trial()

    #expect(await trial.states(of: "com.acme.loomd", minutes: 1) == [nil])
    #expect(await trial.states(of: "com.acme.loom", minutes: 3) == [.idle, .idle, .idle])
    #expect(await trial.service("com.acme.loomd")?.state == .idle)
}

@Test func withoutAnyListTheServicesAreNotKnown() async throws {
    let trial = try await Services(user: { _ in nil }, system: { _ in nil }).trial()

    await trial.run(for: .seconds(120))

    #expect(await trial.engine.services == nil)
    #expect(await trial.engine.overview.status(of: .hogs) == nil)
}

/// The runs that the next print shows are then those of more than ten minutes, and nobody knows of which.
@Test func aPrintThatFailsSpoilsNothing() async throws {
    let trial = try await Services(
        user: { minute in
            [
                service("com.acme.loom", id: Int32(400 + minute), lastExit: .code(1)),
                service("com.acme.weaver"),
            ]
        },
        detail: { minute, label, _ in
            if label == "com.acme.weaver" { return detail(runs: 2) }
            return (3..<20).contains(minute)
                ? nil : detail(runs: 1 + minute, isRunning: true, lastExit: .code(1))
        }
    ).trial()

    #expect(await trial.states(of: "com.acme.loom", minutes: 10).allSatisfy { $0 == .running })
    #expect(await trial.service("com.acme.loom")?.definition != nil)
    #expect(await trial.service("com.acme.loom")?.runs == 3)
    #expect(await trial.states(of: "com.acme.loom", minutes: 13).allSatisfy { $0 == .running })
    #expect(await trial.service("com.acme.loom")?.runs == 24)
    #expect(await trial.service("com.acme.weaver")?.runs == 2)
}

/// The Mac falls asleep between two prints. What they say together is of no one time.
@Test func aReadingWithASleepInTheMiddleCountsForNothing() async throws {
    let time = PretendTime(asleep: [.seconds(130) ..< .seconds(400)])
    let trial = try await Services(
        user: { _ in [service("com.acme.loom", lastExit: .code(1))] },
        detail: { minute, _, _ in
            guard minute == 2 else { return detail(runs: minute < 2 ? 1 : 40, lastExit: .code(1)) }
            time.pass(.seconds(290))
            return detail(runs: 40, lastExit: .code(1))
        }
    ).trial(time: time)

    #expect(await trial.states(of: "com.acme.loom", minutes: 10).allSatisfy { $0 == .failing })
    #expect(await trial.service("com.acme.loom")?.runs == 40)
}
