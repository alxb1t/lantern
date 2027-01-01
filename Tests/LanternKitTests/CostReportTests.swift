import Foundation
import LanternPretend
import Testing

@testable import LanternKit
@testable import LanternTools

extension CostReport {
    /// Twenty minutes in which all was in order: 0.45% of one core and 12 MB.
    fileprivate static func pretend(
        minutes: Int = 20, own: Duration = .milliseconds(1_800),
        tools: Duration = .milliseconds(3_600), mostMemoryBytes: Int = 12_582_912,
        givesWay: GivingWay? = nil, readings: CostReport.Readings = .pretend
    ) -> CostReport {
        CostReport(
            time: .seconds(minutes * 60),
            cost: Cost(
                own: own, tools: tools, memoryBytes: 8_388_608, mostMemoryBytes: mostMemoryBytes),
            givesWay: givesWay, readings: readings,
            recordAtFirst: RecordSize(bytes: 69_632, rows: 0, serviceChanges: 0),
            record: RecordSize(bytes: 118_784, rows: 20, serviceChanges: 30))
    }
}

extension CostReport.Readings {
    fileprivate static let pretend = CostReport.Readings(
        loads: [2.1, 3.25, 6.35], cores: 10, onMains: 3, onBattery: 0, processes: 22, services: 20,
        health: 1)
}

@Test func whatTheEngineCostsIsPrinted() {
    #expect(
        CostReport.pretend().text == """
            The engine ran by itself for 20 min.
            CPU       0.45% of one core: 0.15% its own, 0.30% of its tools; the limit is 1.00%
            memory    12 MB at its highest; the limit is 60 MB
            gave way  nothing
            load      2.10 to 6.35 on 10 cores, 3.90 on average, on mains
            readings  load 3, processes 22, services 20, health 1
            record    49 KB more, with 20 rows and 30 changes of services: at that rate 64800 in 30 days, about 972 KB
            Under both limits.
            """)
}

@Test(arguments: [
    (CostReport.pretend(own: .milliseconds(8_300)), true, "Under both limits."),
    (.pretend(own: .milliseconds(8_500)), false, "Over the limit of the CPU."),
    (.pretend(mostMemoryBytes: 62_914_560), true, "Under both limits."),
    (.pretend(mostMemoryBytes: 62_914_561), false, "Over the limit of the memory."),
    (
        .pretend(tools: .seconds(60), mostMemoryBytes: 99_999_999), false,
        "Over the limit of the CPU and of the memory."
    ),
])
func theCostIsUnderBothLimitsOrItIsNot(report: CostReport, isUnder: Bool, words: String) {
    #expect(report.isUnderTheLimits == isUnder)
    #expect(report.text.hasSuffix("\n" + words))
}

@Test func whatGaveWayIsPrinted() {
    let report = CostReport.pretend(givesWay: Limits.givingWay[2])

    #expect(
        report.text.contains(
            "\ngave way  the services are read each 5 min, the processes each 20 s\n"))
}

/// The engine judges itself after ten minutes.
@Test func aShortRunSaysThatNothingCouldGiveWay() {
    #expect(
        CostReport.pretend(minutes: 2).text.contains(
            "\ngave way  nothing: the engine looks at its cost from 10 min on\n"))
}

@Test func theLoadSaysWhatTheMacRanOn() {
    var readings = CostReport.Readings.pretend
    readings.onBattery = 1
    #expect(CostReport.pretend(readings: readings).text.contains(", on mains and on battery\n"))
    readings.onMains = 0
    #expect(CostReport.pretend(readings: readings).text.contains(" on average, on battery\n"))
    #expect(CostReport.pretend(readings: .init()).text.contains("\nload      not read\n"))
}

/// The engine itself, on a pretend Mac where a second of CPU time goes with each reading of the services.
@Test func theEngineIsMeasuredForAsLongAsIsAsked() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    time.give(.seconds(3_600))
    let services = Counter()
    var mac = Mac.pretend(load: Load(oneMinute: 3, fiveMinutes: 1, fifteenMinutes: 1, cores: 10))
    mac.systemServices = PretendReader {
        services.add()
        // One of them runs at each second reading.
        return [
            Service(
                label: "com.apple.shuttled", domain: .system,
                processID: services.value.isMultiple(of: 2) ? 88 : nil, lastExit: .code(0),
                program: nil, arguments: [], startsOnDemand: true)
        ]
    }
    mac.cost = PretendReader {
        Cost(
            own: .seconds(5), tools: .seconds(7 + services.value), memoryBytes: 1,
            mostMemoryBytes: 2)
    }

    let report = try await CostReport.measure(
        mac, for: .seconds(1_200), in: folder.url, time: time, patience: .seconds(60)
    ) { engine in
        // The services are read beside the rest. The pretend time stands still for them.
        time.beforeEachWait { [weak engine] in await engine?.settle() }
    }

    #expect(time.now.elapsed == .seconds(1_200))
    #expect(report.time == .seconds(1_200))
    #expect(report.readings.loads.count == 21 && report.readings.loads.allSatisfy { $0 == 3 })
    #expect(report.readings.processes == 21 && report.readings.health == 1)
    // The services were read each minute for ten minutes, and each two minutes when that cost too much.
    #expect(report.givesWay == Limits.givingWay[0])
    #expect(report.readings.services == 16)
    // What the process had used before it does not count.
    #expect(report.cost.own == .zero && report.cost.tools == .seconds(services.value))
    #expect(report.record.rows == 20 && report.record.bytes >= report.recordAtFirst.bytes)
    #expect(report.record.serviceChanges == report.readings.services - 1)
    #expect(!report.isUnderTheLimits)
}

@Test(.timeLimit(.minutes(2))) func aMeasureThatIsBrokenOffGivesNoFigures() async throws {
    let folder = try TemporaryFolder()
    let run = Task {
        try await CostReport.measure(.pretend(), for: .seconds(100_000), in: folder.url)
    }
    run.cancel()

    await #expect(throws: CancellationError.self) { try await run.value }
}

/// A time that goes on a little at each look, as a real one does.
private struct CreepingTime: EngineTime {
    let time: PretendTime

    var now: Moment {
        time.pass(.milliseconds(1))
        return time.now
    }

    func wait(until elapsed: Duration, tolerance: Duration) async throws {
        try await time.wait(until: elapsed, tolerance: tolerance)
    }
}

/// The engine begins a moment later than the measure, and so does each of its minutes.
@Test func theLastMinuteOfTheMeasureHasItsRow() async throws {
    let folder = try TemporaryFolder()
    let time = PretendTime()
    time.give(.seconds(3_600))

    let report = try await CostReport.measure(
        .pretend(), for: .seconds(1_200), in: folder.url, time: CreepingTime(time: time),
        patience: .seconds(60))

    #expect(report.record.rows == 20)
}
