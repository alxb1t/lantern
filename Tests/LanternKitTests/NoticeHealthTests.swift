import Foundation
import LanternPretend
import Testing

@testable import LanternKit

// The health notification, through the engine on a pretend Mac: plan 07, *Done when*, and section 6 of the design.

/// The day of the pretend time, the first being 0: it began at 11:00 in Greenwich, so each new day begins 13 hours into
/// one of the trial.
private func day(at time: Duration) -> Int {
    Int((time / .seconds(1) + 11 * 3_600) / 86_400)
}

/// Well into the day with this number, in seconds since the pretend time began.
private func noon(of day: Int) -> Double { Double(day) * 86_400 + 3_600 }

private let worn = Battery(cycles: 251, capacityPercent: 78, condition: "Service Recommended")

/// The battery of each day by its place in the list, and the last one for ever.
private func battery(_ days: [Battery?], _ time: PretendTime) -> PretendReader<Battery> {
    PretendReader { days[min(day(at: time.now.elapsed), days.count - 1)] }
}

@Test func aBatteryThatAsksForServiceSendsOne() async throws {
    let trial = try await NoticeTrial { $0.battery = PretendReader(worn) }

    await trial.run(until: 3 * 3_600)

    #expect(
        await trial.sent == [
            Notice(
                kind: .health(.battery), title: "Battery: service recommended",
                text: "Maximum capacity 78% of the design, after 251 cycles.", target: .health)
        ])
}

/// Not on a day on which it cannot be read, and not after a new start: only after it has been *ok*.
@Test func thereIsNoSecondUntilTheBatteryWasOkAndWarnsAgain() async throws {
    let days = [worn, nil, worn, worn, Battery.pretend, worn]
    let time = PretendTime()
    let folder: TemporaryFolder
    do {
        let trial = try await NoticeTrial(time: time) { $0.battery = battery(days, time) }
        await trial.run(until: noon(of: 2))
        #expect(await trial.titles == ["Battery: service recommended"])
        folder = trial.folder
    }

    let second = try await NoticeTrial(in: folder, time: time) { $0.battery = battery(days, time) }
    await second.run(until: noon(of: 4))
    #expect(await second.sent == [])
    await second.run(until: noon(of: 6))

    #expect(await second.titles == ["Battery: service recommended"])
}

@Test func eachOfTheFiveHasItsWords() async throws {
    let crash = CrashReport(process: "loom", date: noticeMorning(-60), origin: .user)
    let trial = try await NoticeTrial {
        $0.battery = PretendReader(
            Battery(cycles: 1, capacityPercent: 78, condition: "Service Recommended"))
        $0.drive = PretendReader(
            Drive(
                selfTest: "Failing",
                log: DriveLog(criticalWarning: 0, percentageUsed: 103, bytesWritten: 1)))
        $0.heat = PretendReader(HeatState.critical)
        $0.memory = PretendReader(
            Memory(
                bytes: 17_179_869_184, swapBytes: 8_589_934_592, swapUsedBytes: 8_482_560_000))
        $0.pressure = PretendReader(MemoryPressure.critical)
        // The crashes have no state: none is sent for them.
        $0.crashes = PretendReader(Crashes(reports: [crash], unreadable: []))
    }

    await trial.run(until: 600)

    let sent = await trial.sent
    #expect(
        sent.map(\.title) == [
            "Battery: service recommended", "SSD: self-test failing", "SSD: wear 103%",
            "Heat: critical", "Memory: pressure critical",
        ])
    #expect(
        sent.map(\.text) == [
            "Maximum capacity 78% of the design, after 1 cycle.",
            "The self-test no longer reads Verified.", "The drive has reached its rated wear.",
            "macOS is slowing this Mac down.", "Swap in use 7.9 GB of 8 GB.",
        ])
    #expect(sent.allSatisfy { $0.target == .health })
    #expect(sent.map(\.kind) == HealthWarning.allCases.map(Notice.Kind.health))
}

@Test func withoutASwapTheMemorySaysThatThereIsLittleLeft() async throws {
    let trial = try await NoticeTrial {
        $0.memory = PretendReader(nil)
        $0.pressure = PretendReader(MemoryPressure.critical)
    }

    await trial.run(until: 60)

    #expect(await trial.sent.map(\.text) == ["macOS has little memory left."])
}

/// The self-test and the wear warn each by itself. A part of the SSD that cannot be read changes nothing of its own.
@Test func theSelfTestAndTheWearAreToldEachByItself() async throws {
    func drive(_ selfTest: String?, _ wear: Int?) -> Drive {
        Drive(
            selfTest: selfTest,
            log: wear.map { DriveLog(criticalWarning: 0, percentageUsed: $0, bytesWritten: 1) })
    }
    let days = [
        drive("Verified", 100), drive("Failing", 101), drive(nil, 102), drive("Failing", nil),
        drive("Failing", 99), drive("Failing", 100), drive("Verified", 100),
        drive("Failing", 100),
    ]
    let time = PretendTime()
    let trial = try await NoticeTrial(time: time) {
        $0.drive = PretendReader { days[min(day(at: time.now.elapsed), days.count - 1)] }
    }

    var told: [[String]] = []
    for day in days.indices {
        await trial.run(until: noon(of: day))
        told.append(await trial.titles)
    }

    let wear = "SSD: wear 100%"
    let failing = "SSD: self-test failing"
    #expect(
        told == [
            [wear], [wear, failing], [wear, failing], [wear, failing], [wear, failing],
            [wear, failing, wear], [wear, failing, wear], [wear, failing, wear, failing],
        ])
}

/// *Watch* is enough to forget it, and a value that could not be read is not.
@Test func aHeatThatWasSeriousAndTurnsCriticalIsToldAgain() async throws {
    let hours: [HeatState?] = [.critical, nil, .critical, .serious, .critical]
    let time = PretendTime()
    let trial = try await NoticeTrial(time: time) {
        $0.heat = PretendReader {
            hours[min(Int(time.now.elapsed / .seconds(3_600)), hours.count - 1)]
        }
    }

    await trial.run(until: 3 * 3_600)
    #expect(await trial.sent.count == 1)
    await trial.run(until: 6 * 3_600)

    #expect(await trial.titles == ["Heat: critical", "Heat: critical"])
}
