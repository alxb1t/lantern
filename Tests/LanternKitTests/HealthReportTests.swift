import Foundation
import LanternPretend
import Testing

@testable import LanternKit

// What `make health` prints.

private let clock = ClockStyle(has24Hours: true, timeZone: .gmt)
/// The 26th of December 2026.
private let now = Day(number: 20_261_226).start(in: .gmt) + 14 * 3_600

@Test func theFiveValuesArePrintedWithTheirStates() {
    let reports = [
        CrashReport(process: "loom", date: now - 3 * 86_400, origin: .user),
        CrashReport(process: "shuttled", date: now - 9 * 86_400, origin: .system),
    ]
    let mac = Mac.pretend(
        battery: Battery(
            cycles: 244, capacityPercent: 80, condition: "Good", designCycles: 1_000),
        memory: Memory(
            bytes: 17_179_869_184, swapBytes: 9_663_676_416, swapUsedBytes: 8_267_812_045),
        pressure: .warning, crashes: Crashes(reports: reports, unreadable: []))

    #expect(
        mac.healthReport(clock: clock, now: now) == """
            Battery  80%       of design capacity  ok     244 of 1000 cycles. Condition: Normal.
            SSD      Verified  self-test           ok     Wear: 2%.
            Heat     Normal    thermal state       ok     Now 42 °C.
            Memory   Warning   memory pressure     watch  Swap: 7.7 of 9 GB in use.
            Crashes  2         reports in 30 days         Newest: loom, 23 Dec.
            """)
}

@Test func whatTheMacDoesNotGiveIsPrintedAsNotAvailable() {
    let mac = Mac.pretend(
        battery: nil, drive: nil, heat: .serious, temperatures: nil, memory: nil, pressure: nil,
        crashes: nil)

    #expect(
        mac.healthReport(clock: clock, now: now) == """
            Battery  not available
            SSD      not available
            Heat     Serious  thermal state  watch  Degrees: not available.
            Memory   not available
            Crashes  not available
            """)
}
