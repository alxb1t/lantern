import Foundation
import LanternPretend
import Testing

@testable import LanternKit

// The words of the popover, held against those of its frames and against the rules of the design.

private struct Frame {
    /// All that is written in it, in the order of the page.
    let texts: [String]
    /// What VoiceOver says of its drawings.
    let labels: [String]

    init(_ scene: PopoverScene) throws {
        let file = packageFolder.appending(path: "docs/design/html/\(scene.frame).dark.html")
        let page = try String(contentsOf: file, encoding: .utf8)
        let popover = try #require(page.range(of: "role=\"dialog\""))
        let html = page[popover.upperBound...]
        texts = html.matches(of: />([^<>]+)</).map {
            $0.1.trimmingCharacters(in: .whitespacesAndNewlines)
        }.filter { !$0.isEmpty }
        labels = html.matches(of: /role="img" aria-label="([^"]*)"/).map { String($0.1) }
    }
}

extension PopoverContent {
    fileprivate var texts: [String] {
        [line]
            + rows.flatMap { row in
                let side: [String] =
                    switch row.side {
                    case .state(let words): [words.text]
                    case .noHistory(let text): [text]
                    case .nothing, .chart: []
                    }
                return [row.name] + row.value.map(\.text) + side
            } + [readTime].compactMap(\.self) + ["Open Lantern"]
    }
}

extension PopoverScene {
    /// The scene as plan 06 reads it. A frame with a battery at 80% has Health at *watch*, and such a battery is *ok*
    /// now (D1): the memory at *warning* holds the state there (D2, D8).
    var overviewByPlan06: Overview {
        var overview = overview
        if case .read(var health) = overview.health, health.battery?.value.capacityPercent == 80 {
            health.memory = Dated(MemoryUse(pressure: .warning, memory: nil), date: .now)
            overview.health = .read(health)
        }
        return overview
    }
}

@Test(arguments: PopoverScene.allCases)
func eachStateSaysTheWordsOfItsFrame(scene: PopoverScene) throws {
    let content = PopoverContent(scene.overviewByPlan06, clock: PopoverScene.clock)
    let frame = try Frame(scene)

    // The row names the memory where the frames name that battery.
    #expect(
        content.texts == frame.texts.map { $0 == "battery 80%" ? "memory pressure warning" : $0 })
    #expect(content.sign.label == frame.labels.first)
    #expect(content.isOnBattery == (scene == .onBattery))
}

@Test func withoutDataEachValueReadsReadingAndHasNoState() {
    // What was read before counts no more: nobody knows whether it still holds.
    var overview = PopoverScene.warnings.overview
    overview.now = nil
    let content = PopoverContent(overview, clock: PopoverScene.clock)

    #expect(content.line == "No reading yet.")
    #expect(content.sign == .out)
    #expect(content.readTime == nil)
    #expect(content.rows.map(\.value) == Array(repeating: [.soft("reading")], count: 4))
    #expect(content.rows.allSatisfy { $0.status == nil && $0.side == .nothing })
}

// The line of words.

/// The line for views with these states. The load is overloaded when it is at *watch*, and else as it is given.
private func line(
    _ states: [Topic: Status], load: Double = 2, clock: ClockStyle = PopoverScene.clock
) -> String {
    let normal = PopoverScene.normal.overview.now
    let now = Now(
        date: normal?.date ?? .now,
        load: Load(
            oneMinute: states[.load] == .watch ? 12 : load, fiveMinutes: 1, fifteenMinutes: 1,
            cores: 10),
        levelSince: normal?.levelSince ?? .now, isOnMains: true)
    let rows = Topic.allCases.map { PopoverRow($0, value: [], status: states[$0] ?? .ok) }
    return PopoverContent.line(of: rows, now: now, clock: clock)
}

@Test func warningsAreCountedAlone() {
    #expect(line([.disk: .warn]) == "One warning.")
    #expect(line([.disk: .warn, .load: .watch, .hogs: .watch]) == "One warning.")
    #expect(line([.disk: .warn, .hogs: .warn]) == "Two warnings.")
    #expect(line([.disk: .warn, .hogs: .warn, .health: .warn]) == "Three warnings.")
    // The load is never at *warn*, but the design has words for it.
    #expect(
        line([.load: .warn, .disk: .warn, .hogs: .warn, .health: .warn]) == "Four warnings.")
}

@Test func thingsToLookAtAreCounted() {
    #expect(line([.hogs: .watch]) == "One thing to look at.")
    #expect(line([.hogs: .watch, .health: .watch]) == "Two things to look at.")
    #expect(line([.load: .watch, .hogs: .watch]) == "Two things to look at.")
    #expect(line([.load: .watch, .hogs: .watch, .health: .watch]) == "Three things to look at.")
    #expect(
        line([.load: .watch, .disk: .watch, .hogs: .watch, .health: .watch])
            == "Four things to look at.")
}

@Test func withNothingToLookAtTheLineTellsOfTheLoad() {
    #expect(line([.load: .watch]) == "Overloaded since 10:41.")
    #expect(line([:], load: 7) == "Busy since 10:41.")
    #expect(line([.disk: .watch], load: 7) == "One thing to look at.")
    #expect(line([:]) == "All quiet.")
    let twelve = ClockStyle(has24Hours: false, timeZone: .gmt)
    #expect(line([.load: .watch], clock: twelve) == "Overloaded since 10:41 AM.")
}

@Test func aViewOfWhichNothingIsKnownDoesNotCount() {
    let now = PopoverScene.allIsWell.overview.now
    #expect(PopoverContent(Overview(now: now)).line == "All quiet.")
    let one = Overview(now: now, services: .read(UnwellServices(failing: 3)), health: .notAvailable)
    #expect(PopoverContent(one).line == "One thing to look at.")
}

// The rows.

/// The row of a view when all else is as on a normal day.
private func row(
    _ view: Topic, _ change: (inout Overview) -> Void
) throws -> PopoverRow {
    var overview = PopoverScene.normal.overview
    change(&overview)
    let content = PopoverContent(overview, clock: PopoverScene.clock)
    return try #require(content.rows.first { $0.view == view })
}

private func known(
    battery: Battery? = nil, drive: Drive? = nil, heat: HeatState? = nil, memory: MemoryUse? = nil,
    crashes: Int? = nil
) -> Answer<Health> {
    func dated<Value>(_ value: Value?) -> Dated<Value>? { value.map { Dated($0, date: .now) } }
    return .read(
        Health(
            battery: dated(battery), drive: dated(drive),
            heat: dated(
                heat.map { Heat(state: $0, degrees: nil, secondsAboveNominal: 0) }),
            memory: dated(memory),
            crashes: dated(crashes.map { CrashCount(count: $0, newest: nil) })))
}

private func wear(_ percent: Int, selfTest: String? = "Verified") -> Drive {
    Drive(
        selfTest: selfTest,
        log: DriveLog(criticalWarning: 0, percentageUsed: percent, bytesWritten: 1))
}

private func swap(_ gigabytes: Double, _ pressure: MemoryPressure?) -> MemoryUse {
    MemoryUse(
        pressure: pressure,
        memory: Memory(
            bytes: 1 << 34, swapBytes: 1 << 33, swapUsedBytes: Int(gigabytes * 1_073_741_824)))
}

private let goodBattery = Battery(cycles: 9, capacityPercent: 91, condition: "Good")
private let fadedBattery = Battery(cycles: 900, capacityPercent: 80, condition: "Normal")
private let brokenBattery = Battery(
    cycles: 900, capacityPercent: 78, condition: "Service Recommended")

private struct HealthInWords: Sendable {
    let words: String
    let status: Status
    let health: Answer<Health>
    init(_ words: String, _ status: Status, _ health: Answer<Health>) {
        (self.words, self.status, self.health) = (words, status, health)
    }

    static let all: [Self] = [
        Self(
            "battery 91%", .ok,
            known(battery: goodBattery, memory: swap(6.8, .normal), crashes: 44)),
        Self(
            "memory pressure warning", .watch,
            known(battery: goodBattery, memory: swap(6.8, .warning))),
        Self(
            "memory pressure critical", .warn,
            known(battery: goodBattery, memory: swap(7.5, .critical))),
        // The swap says nothing of the state, however full it is.
        Self("battery 80%", .ok, known(battery: fadedBattery, memory: swap(8, .normal))),
        Self(
            "battery needs service", .warn,
            known(battery: brokenBattery, memory: swap(1, .warning))),
        Self(
            "SSD failing", .warn, known(battery: goodBattery, drive: wear(3, selfTest: "Failing"))),
        Self("SSD wear 85%", .watch, known(battery: goodBattery, drive: wear(85))),
        Self("SSD wear 100%", .warn, known(battery: goodBattery, drive: wear(100))),
        Self("heat serious", .watch, known(battery: goodBattery, heat: .serious)),
        Self("heat critical", .warn, known(battery: goodBattery, heat: .critical)),
        // A Mac without a battery, and then without more.
        Self("SSD verified", .ok, known(drive: wear(3), heat: .fair)),
        Self("heat normal", .ok, known(heat: .nominal, memory: swap(1, .normal))),
        Self("memory pressure normal", .ok, known(memory: swap(1, .normal))),
        Self(
            "memory pressure critical", .warn,
            known(memory: MemoryUse(pressure: .critical, memory: nil))),
    ]
}

@Test(arguments: HealthInWords.all)
private func theHealthIsToldByItsWorstValue(expected: HealthInWords) throws {
    let row = try row(.health) { $0.health = expected.health }

    #expect(row.value == [.strong(expected.words)])
    #expect(row.status == expected.status)
}

@Test(arguments: [
    (0, 0, "nothing failing", Status.ok), (1, 0, "1 failing service", .watch),
    (2, 0, "2 failing services", .watch), (2, 1, "1 crash-looping service", .warn),
    (0, 3, "3 crash-looping services", .warn),
])
func theHogsAreToldByTheWorstKind(
    failing: Int, crashLooping: Int, words: String, status: Status
) throws {
    let services = UnwellServices(failing: failing, crashLooping: crashLooping)
    let row = try row(.hogs) { $0.services = .read(services) }

    #expect(row.value == [.strong(words)])
    #expect(row.status == status)
}

@Test func theDiskIsToldInOneUnitWhereItCan() throws {
    func value(free: Int, of bytes: Int) throws -> [PopoverRow.Words] {
        try row(.disk) { $0.disk = .read(Disk(bytes: bytes, freeBytes: free)) }.value
    }
    #expect(
        try value(free: 90_900_000_000, of: 494_384_795_648)
            == [.strong("91 GB"), .soft("free of 494")])
    #expect(
        try value(free: 50_000_000, of: 494_384_795_648)
            == [.strong("50 MB"), .soft("free of 494 GB")])
}

@Test func whatIsNotThereSaysWhyAndHasNoState() throws {
    for (answer, words) in [(Answer<Disk>.notReadYet, "reading"), (.notAvailable, "not available")]
    {
        let row = try row(.disk) { $0.disk = answer }
        #expect(row.value == [.soft(words)])
        #expect(row.status == nil)
        #expect(row.side == .nothing)
    }
    // Crashes have no state, so alone they are no answer to how the Mac is.
    let crashes = try row(.health) { $0.health = known(crashes: 12) }
    #expect(crashes.value == [.soft("not available")])
}

@Test func aBusyLoadIsWell() throws {
    let row = try row(.load) {
        $0.now = $0.now.map {
            Now(
                date: $0.date,
                load: Load(oneMinute: 7.25, fiveMinutes: 1, fifteenMinutes: 1, cores: 10),
                levelSince: $0.date, isOnMains: true)
        }
    }
    #expect(row.value.last == .soft("busy"))
    #expect(row.status == .ok)
}

@Test func voiceOverSaysARowWithItsState() {
    func labels(_ scene: PopoverScene) -> [String] {
        PopoverContent(scene.overview, clock: PopoverScene.clock).rows.map(\.label)
    }
    #expect(
        labels(.warnings) == [
            "Load, 18.9 overloaded, Load, last hour", "Disk, 19 GB free of 460, warn",
            "Hogs, 1 crash-looping service, warn", "Health, battery needs service, warn",
        ])
    #expect(labels(.firstDay).first == "Load, 4.1 calm, no history yet")
    #expect(labels(.noData).last == "Health, reading")
}

// The time of day.

@Test(arguments: [
    (0, "00:00:07", "12:00:07 AM"), (545, "09:05:07", "9:05:07 AM"),
    (720, "12:00:07", "12:00:07 PM"), (872, "14:32:07", "2:32:07 PM"),
])
func aTimeIsWrittenAsTheUserHasSetIt(minutes: Int, inDay: String, inHalves: String) {
    let date = Day(number: 20_261_226).start(in: .gmt) + Double(minutes * 60 + 7)

    #expect(
        ClockStyle(has24Hours: true, timeZone: .gmt).words(for: date, withSeconds: true) == inDay)
    #expect(
        ClockStyle(has24Hours: false, timeZone: .gmt).words(for: date, withSeconds: true)
            == inHalves)
}
