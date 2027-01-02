import Foundation
import Testing

@testable import LanternKit
@testable import LanternTools

private let end = Date(timeIntervalSince1970: 1_798_714_862)

private func use(_ name: String, _ app: String?, percent: Double) -> ProcessUse {
    ProcessUse(
        name: name, app: app, cpuTime: .milliseconds(percent * 600), over: .seconds(60),
        residentBytes: 1_024)
}

@Test func aRowIsOneLine() {
    let minute = Minute(start: end - 60, end: end, load: 142.254, cores: 10)
    let processes = [
        use("weaver", "Loom Studio", percent: 112.4), use("shuttled", "macOS", percent: 29),
        use("loomd", nil, percent: 0.4),
    ]

    #expect(
        minute.line(processes, timeZone: .gmt)
            == "11:01:02  60 s   load 142.25 overloaded  weaver 112% (Loom Studio), shuttled 29% (macOS), "
            + "loomd 0%")
}

@Test func aLongListIsCutShort() {
    let minute = Minute(start: end - 300, end: end, load: 1, cores: 10)
    let processes = (1...7).map { use("loom\($0)", nil, percent: 5) }

    #expect(
        minute.line(processes, timeZone: .gmt)
            == "11:01:02  300 s  load 1.00 calm         loom1 5%, loom2 5%, loom3 5%, loom4 5%, "
            + "loom5 5%")
    #expect(
        minute.line([], timeZone: .gmt)
            == "11:01:02  300 s  load 1.00 calm         no process was measured")
}

@Test func aSleepIsOneLine() {
    #expect(
        DateInterval(start: end - 3_600, end: end).sleepLine(timeZone: .gmt)
            == "11:01:02  The Mac slept since 10:01:02")
}

@Test(arguments: [
    (ServiceState.failing, LastExit.code(78), "is failing since 2026-12-31 11:01:02: exit code 78"),
    (.crashLooping, .signal(11), "is crash-looping since 2026-12-31 11:01:02: signal 11"),
    (.running, .never, "is running since 2026-12-31 11:01:02: no run has ended"),
])
func aServiceIsOneLine(state: ServiceState, lastExit: LastExit, words: String) {
    let service = KnownService(
        id: ServiceID(label: "com.acme.loomd", domain: .system), state: state, since: end,
        lastExit: lastExit, runs: 5, owner: .otherSoftware, program: nil, arguments: [],
        definition: nil)

    #expect(service.line(at: end + 60, timeZone: .gmt) == "11:02:02  com.acme.loomd \(words)")
}

@Test func theHealthIsOneLine() {
    let health = Health(
        battery: Dated(
            Battery(cycles: 244, capacityPercent: 80, condition: "Good"), date: end),
        drive: Dated(Drive(selfTest: "Verified", log: nil), date: end),
        heat: Dated(Heat(state: .fair, degrees: 53.46, secondsAboveNominal: 5_400), date: end),
        memory: Dated(
            MemoryUse(
                pressure: .critical,
                memory: Memory(
                    bytes: 17_179_869_184, swapBytes: 9_663_676_416, swapUsedBytes: 8_589_934_592)),
            date: end),
        crashes: Dated(
            CrashCount(
                count: 44, newest: CrashReport(process: "weaver", date: end, origin: .user)),
            date: end),
        disk: Dated(Disk(bytes: 494_400_000_000, freeBytes: 91_400_000_000), date: end))

    #expect(
        health.line(at: end, timeZone: .gmt) == "11:01:02  battery 80%, 244 cycles, Good (ok); "
            + "SSD Verified, wear not available (ok); heat fair, 53 °C, 1.5 h above nominal today (ok); "
            + "memory pressure critical, 8 GB of 9 GB swap in use (warn); 44 crashes in 30 days; "
            + "disk 91 GB of 494 GB free (ok)")
}

@Test func whatIsMissingInTheHealthSaysSo() {
    let health = Health(
        drive: Dated(
            Drive(
                selfTest: nil,
                log: DriveLog(criticalWarning: 0, percentageUsed: 4, bytesWritten: 0)), date: end),
        heat: Dated(Heat(state: .nominal, degrees: nil, secondsAboveNominal: 0), date: end),
        memory: Dated(MemoryUse(pressure: .normal, memory: nil), date: end))

    #expect(
        health.line(at: end, timeZone: .gmt) == "11:01:02  battery not available; "
            + "SSD not available, wear 4%; heat nominal, 0.0 h above nominal today (ok); "
            + "memory pressure normal (ok); crashes not available; disk not available")
}

@Test(arguments: [
    (0.01243, Limits.givingWay[1], "1.24% of one core: the services are read each 5 min"),
    (
        0.0214, Limits.givingWay[2],
        "2.14% of one core: the services are read each 5 min, the processes each 20 s"
    ),
    (0.0041, nil, "0.41% of one core: nothing gives way any more"),
])
func whatGivesWayIsOneLine(overADay: Double, givesWay: GivingWay?, words: String) {
    let cost = EngineCost(overADay: overADay, givesWay: givesWay)

    #expect(cost.line(at: end, timeZone: .gmt) == "11:01:02  The engine costs \(words)")
}

@Test func aScanOfTheDiskIsOneLine() {
    let used = FolderUse(bytes: 21_000_000_000, lastUsed: end)
    let project = DependencyProject(
        path: "/Users/loom/Code/shuttle", folders: 2, bytes: 1_500_000_000, lastTouched: nil)
    let scan = DiskScan(
        start: end - 120, end: end,
        places: [
            .toolCaches: PlaceReading(.read(used), date: end),
            .docker: PlaceReading(.notAllowed, date: end),
            .downloads: PlaceReading(.notFound, date: end),
        ],
        projects: [project, project])

    #expect(
        scan.line(timeZone: .gmt)
            == "11:01:02  The disk was scanned in 2 min: Tool caches 21 GB, Docker not allowed, "
            + "Downloads not found; 2 projects with 3 GB of dependency folders")
}
