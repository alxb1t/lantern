import Foundation
import Testing

@testable import LanternKit

// The words of the Health view: `docs/design/SPEC.md`, section 5.4, with the changes of plan 06.

private let clock = ClockStyle(has24Hours: true, timeZone: .gmt)
/// The 26th of December 2026, in the afternoon.
private let now = Day(number: 20_261_226).start(in: .gmt) + 14 * 3_600

private func dated<Value>(_ value: Value?) -> Dated<Value>? { value.map { Dated($0, date: now) } }

private func content(
    _ health: Health = Health(), isAsked: Bool = true, began: Day? = Day(number: 20_261_001)
) -> HealthContent {
    let history = HealthHistory(health: health, isAsked: isAsked, began: began)
    return HealthContent(history, now: now, clock: clock)
}

private func row(_ value: HealthValue, _ health: Health) throws -> HealthRow {
    try #require(content(health).rows.first { $0.value == value })
}

/// What a row says, without its trend.
private struct Said: Equatable, CustomTestStringConvertible {
    var status: Status?
    var figure: HealthRow.Figure
    var unit: String?
    var line: String?

    init(_ status: Status?, _ figure: String, _ unit: String?, _ line: String?) {
        (self.status, self.figure, self.unit, self.line) = (status, .value(figure), unit, line)
    }

    init(missing status: Status? = nil, _ unit: String? = nil, _ line: String? = nil) {
        (self.status, figure, self.unit, self.line) =
            (status, .missing("not available"), unit, line)
    }

    init(_ row: HealthRow) {
        (status, figure, unit, line) = (row.status, row.figure, row.unit, row.line)
    }

    var testDescription: String { "\(figure.text), \(line ?? "no line")" }
}

private func battery(
    _ percent: Int, _ condition: String = "Good", cycles: Int = 244, of design: Int? = 1_000
) -> Health {
    Health(
        battery: dated(
            Battery(
                cycles: cycles, capacityPercent: percent, condition: condition,
                designCycles: design)))
}

private func drive(_ selfTest: String?, wear: Int?) -> Health {
    let log = wear.map { DriveLog(criticalWarning: 0, percentageUsed: $0, bytesWritten: 1) }
    return Health(drive: dated(Drive(selfTest: selfTest, log: log)))
}

private func heat(_ state: HeatState, degrees: Double?) -> Health {
    Health(heat: dated(Heat(state: state, degrees: degrees, secondsAboveNominal: 0)))
}

private let gigabyte = 1_073_741_824.0

private func memory(_ pressure: MemoryPressure?, swap used: Double?, of all: Double = 9) -> Health {
    let memory = used.map {
        Memory(
            bytes: 1 << 34, swapBytes: Int(all * gigabyte), swapUsedBytes: Int($0 * gigabyte))
    }
    return Health(memory: dated(MemoryUse(pressure: pressure, memory: memory)))
}

private func crashes(_ count: Int, newest: String?, day: Int = 20_261_223) -> Health {
    let report = newest.map {
        CrashReport(process: $0, date: Day(number: day).start(in: .gmt) + 60, origin: .user)
    }
    return Health(crashes: dated(CrashCount(count: count, newest: report)))
}

@Test func theFiveRowsStandInTheirOrder() {
    let rows = content().rows

    #expect(rows.map(\.value) == [.battery, .drive, .heat, .memory, .crashes])
    #expect(rows.map(\.name) == ["Battery", "SSD", "Heat", "Memory", "Crashes"])
}

@Test(
    arguments: [
        (
            battery(80),
            Said(.ok, "80%", "of design capacity", "244 of 1000 cycles. Condition: Normal.")
        ),
        (
            battery(79, "Normal", of: nil),
            Said(.ok, "79%", "of design capacity", "244 cycles. Condition: Normal.")
        ),
        (
            battery(96, cycles: 1, of: nil),
            Said(.ok, "96%", "of design capacity", "1 cycle. Condition: Normal.")
        ),
        // Any other condition is macOS's own word, with a capital at its beginning alone.
        (
            battery(78, "Service Recommended", cycles: 251),
            Said(
                .warn, "78%", "of design capacity",
                "251 of 1000 cycles. Condition: Service recommended.")
        ),
    ])
private func theRowOfTheBattery(health: Health, said: Said) throws {
    #expect(Said(try row(.battery, health)) == said)
}

@Test(
    arguments: [
        (drive("Verified", wear: nil), Said(.ok, "Verified", "self-test", "Wear: not available.")),
        (drive("Verified", wear: 4), Said(.ok, "Verified", "self-test", "Wear: 4%.")),
        (drive("Failing", wear: nil), Said(.warn, "Failing", "self-test", "Wear: not available.")),
        // Without the self-test there is the wear, with the state that it has.
        (drive(nil, wear: 4), Said(missing: nil, "self-test", "Wear: 4%.")),
        (drive(nil, wear: 85), Said(missing: .watch, "self-test", "Wear: 85%.")),
        (drive(nil, wear: nil), Said(missing: nil)),
    ])
private func theRowOfTheSSD(health: Health, said: Said) throws {
    #expect(Said(try row(.drive, health)) == said)
}

@Test(
    arguments: [
        (heat(.nominal, degrees: 51.6), Said(.ok, "Normal", "thermal state", "Now 52 °C.")),
        (heat(.fair, degrees: nil), Said(.ok, "Fair", "thermal state", "Degrees: not available.")),
        (heat(.serious, degrees: 98), Said(.watch, "Serious", "thermal state", "Now 98 °C.")),
        (heat(.critical, degrees: 104), Said(.warn, "Critical", "thermal state", "Now 104 °C.")),
    ])
private func theRowOfTheHeat(health: Health, said: Said) throws {
    #expect(Said(try row(.heat, health)) == said)
}

/// The swap is counted in 1024s.
@Test(
    arguments: [
        (
            memory(.normal, swap: 7.7),
            Said(.ok, "Normal", "memory pressure", "Swap: 7.7 of 9 GB in use.")
        ),
        (
            memory(.warning, swap: 9),
            Said(.watch, "Warning", "memory pressure", "Swap: 9 of 9 GB in use.")
        ),
        (
            memory(.critical, swap: 80 / 1_024, of: 1),
            Said(.warn, "Critical", "memory pressure", "Swap: 80 MB of 1 GB in use.")
        ),
        (memory(.normal, swap: 0), Said(.ok, "Normal", "memory pressure", "Swap: none in use.")),
        (
            memory(.normal, swap: nil),
            Said(.ok, "Normal", "memory pressure", "Swap: not available.")
        ),
        // The pressure leads the row: without it the swap is still told.
        (
            memory(nil, swap: 7.7),
            Said(missing: nil, "memory pressure", "Swap: 7.7 of 9 GB in use.")
        ),
        (memory(nil, swap: nil), Said(missing: nil)),
    ])
private func theRowOfTheMemory(health: Health, said: Said) throws {
    #expect(Said(try row(.memory, health)) == said)
}

/// They have no state, however many there are (plan 06, D12).
@Test(
    arguments: [
        (
            crashes(44, newest: "loom"),
            Said(nil, "44", "reports in 30 days", "Newest: loom, 23 Dec.")
        ),
        (
            crashes(1, newest: "shuttled", day: 20_261_203),
            Said(nil, "1", "report in 30 days", "Newest: shuttled, 3 Dec.")
        ),
        (crashes(0, newest: nil), Said(nil, "0", "reports in 30 days", "None on disk.")),
    ])
private func theRowOfTheCrashes(health: Health, said: Said) throws {
    #expect(Said(try row(.crashes, health)) == said)
}

@Test(arguments: [(false, "reading"), (true, "not available")])
func aValueThatIsNotThereSaysWhyAndNothingElse(isAsked: Bool, words: String) {
    for row in content(isAsked: isAsked).rows {
        #expect(row.figure == .missing(words))
        #expect(row.status == nil && row.unit == nil && row.line == nil && row.trend == nil)
    }
}

/// What is there from earlier in the day is shown before the Mac was asked again.
@Test func whatIsThereBeforeTheMacWasAskedIsShown() {
    let rows = content(battery(80), isAsked: false).rows

    #expect(rows.map(\.figure.text) == ["80%", "reading", "reading", "reading", "reading"])
}

/// The days are those of the calendar, from the first row of the record (plan 06, D9).
@Test(
    arguments: [
        (20_261_226, "Trends start today, with one reading each. Crash reports go back 30 days."),
        (20_261_225, "Trends started 25 Dec. Crash reports go back 30 days."),
        (20_261_220, "Trends started 20 Dec. Crash reports go back 30 days."),
        // The eighth day.
        (20_261_219, nil),
        (20_251_226, nil),
        (nil, nil),
    ] as [(Int?, String?)])
func theFirstDaysHaveALineAboveTheRows(began: Int?, line: String?) {
    #expect(content(began: began.map { Day(number: $0) }).firstDays == line)
}
