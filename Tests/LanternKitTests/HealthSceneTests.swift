import LanternPretend
import Testing

@testable import LanternKit

/// The reports of each of the last weeks, the newest week last.
private func reports(_ scene: HealthScene, weeks: Int) -> [Int] {
    let days = scene.history.days.suffix(weeks * 7)
    return stride(from: days.startIndex, to: days.endIndex, by: 7).map { start in
        days[start..<start + 7].reduce(0) { $0 + ($1.crashReports ?? 0) }
    }
}

@Test func thePretendYearHasItsFigures() throws {
    let history = HealthScene.now.history
    #expect(history.days.count == 364)
    #expect(history.days.first?.health.battery?.value.capacityPercent == 88)
    #expect(history.health.battery?.value.capacityPercent == 80)
    #expect(history.health.memory?.value.pressure == .warning)
    #expect(reports(.now, weeks: 4) == [2, 1, 3, 2])
    #expect(history.health.crashes?.value.count == 8)
    #expect(HealthScene.allIsWell.history.health.battery?.value.capacityPercent == 91)
    #expect(HealthScene.warnAndNotAvailable.history.health.battery?.value.capacityPercent == 78)
    #expect(HealthScene.warnAndNotAvailable.history.days.allSatisfy { $0.health.drive == nil })
}

/// Of the days before it the record has the crash reports alone, 30 days of them.
@Test func thePretendFirstDayHasOneReadingAndThirtyDaysOfReports() {
    let history = HealthScene.firstDay.history
    let read = history.days.filter { $0.health != Health() }
    #expect(history.days.count == 31)
    #expect(read.map(\.day) == [history.began])
    #expect(reports(.firstDay, weeks: 4) == [2, 1, 3, 2])
}

/// The mark of Health in the sidebar: *watch*, *warn* for the battery, and none when all is well.
@Test func theWindowRoundAPretendSceneMarksHealthAsItsValuesStand() {
    func mark(_ scene: HealthScene) -> Status? {
        WindowContent(scene.overview, clock: PopoverScene.clock).mark(of: .health)
    }
    #expect(mark(.now) == .watch)
    #expect(mark(.firstDay) == .watch)
    #expect(mark(.allIsWell) == nil)
    #expect(mark(.warnAndNotAvailable) == .warn)
}

@Test func thePretendHealthScenesHaveTheWordsAndStatesOfThisTable() {
    let now = HealthScene.now.content
    #expect(now.firstDays == nil)
    #expect(now.rows.map(\.name) == ["Battery", "SSD", "Heat", "Memory", "Crashes"])
    #expect(now.rows.map(\.figure.text) == ["80%", "Verified", "Normal", "Warning", "8"])
    #expect(
        now.rows.map(\.unit) == [
            "of design capacity", "self-test", "thermal state", "memory pressure",
            "reports in 30 days",
        ])
    #expect(
        now.rows.map(\.line) == [
            "244 of 1000 cycles. Condition: Normal.", "Wear: not available.",
            "Degrees: not available.", "Swap: 6.8 of 8 GB in use.",
            "Newest: swiftpm-testing-helper, 23 Dec.",
        ])
    #expect(now.rows.map(\.status) == [.ok, .ok, .ok, .watch, nil])
    #expect(now.rows.map { $0.trend?.marks.count } == [52, 52, 52, 52, 52])

    let first = HealthScene.firstDay.content
    #expect(
        first.firstDays
            == "Trends start today, with one reading each. Crash reports go back 30 days.")
    #expect(first.rows.prefix(4).map { $0.trend?.marks.count } == [1, 1, 1, 1])

    let well = HealthScene.allIsWell.content
    #expect(well.rows.map(\.figure.text) == ["91%", "Verified", "Normal", "Normal", "8"])
    #expect(well.rows[0].line == "96 of 1000 cycles. Condition: Normal.")
    #expect(well.rows[3].line == "Swap: 1.2 of 2 GB in use.")
    #expect(well.rows.map(\.status) == [.ok, .ok, .ok, .ok, nil])

    let warn = HealthScene.warnAndNotAvailable.content
    #expect(warn.rows[0].status == .warn)
    #expect(warn.rows[0].line == "251 of 1000 cycles. Condition: Service recommended.")
    let drive = warn.rows[1]
    #expect(drive.figure == .missing("not available"))
    #expect(drive.unit == nil && drive.line == nil && drive.status == nil && drive.trend == nil)
}

/// Every scene of the view was read at the same moment, and so each picture says the same read time.
@Test(arguments: HealthScene.allCases)
func theWindowRoundAPretendSceneWasReadAtTheMomentOfThemAll(scene: HealthScene) {
    let window = WindowContent(scene.overview, clock: PopoverScene.clock)
    #expect(window.readTime == "Read 14:32:05")
    #expect(window.mark(of: .hogs) == (scene == .allIsWell ? nil : .watch))
}
