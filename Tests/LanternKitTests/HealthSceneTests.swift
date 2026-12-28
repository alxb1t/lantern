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

@Test func thePretendYearHasTheFiguresOfTheFrames() throws {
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

/// The mark of Health in the sidebar is that of the frames: *watch*, *warn* for the battery, and none when all is well.
@Test func theWindowRoundAPretendSceneHasTheMarksOfItsFrame() {
    func mark(_ scene: HealthScene) -> Status? {
        WindowContent(scene.overview, clock: PopoverScene.clock).mark(of: .health)
    }
    #expect(mark(.now) == .watch)
    #expect(mark(.firstDay) == .watch)
    #expect(mark(.allIsWell) == nil)
    #expect(mark(.warnAndNotAvailable) == .warn)
}
