import Foundation
import LanternPretend
import Testing

@testable import LanternKit

/// 14:32 in Greenwich on 28 December, a full minute.
private let end = Date(timeIntervalSince1970: 1_798_468_320)
private let clock = ClockStyle(has24Hours: true, timeZone: .gmt)

private func hog(
    _ name: String, app: String? = "Loom", minutes: Double = 101, bytes: Int = 1_288_490_189,
    byStretch: [Int] = []
) -> HogsDay.Hog {
    HogsDay.Hog(
        name: name, app: app, cpuTime: .seconds(minutes * 60), residentBytes: bytes,
        byStretch: byStretch.map { .seconds($0) })
}

private func processes(
    _ period: HogsPeriod = .day, began: TimeInterval? = 30 * 86_400, hasRows: [Bool]? = nil,
    _ hogs: [HogsDay.Hog] = [], isLit: Bool = true
) -> HogsContent.Processes? {
    let day = HogsDay(
        period: period, end: end, historyBegan: began.map { end - $0 }, hasRows: hasRows,
        processes: hogs)
    return HogsContent(list: .processes, period: period, day: day, isLit: isLit, clock: clock)
        .processes
}

private let titles: [(HogsPeriod, Double, String)] = [
    (HogsPeriod.day, 2_880, "CPU time since 13:44"),
    (.week, 2_880, "CPU time since 13:44"),
    // Since yesterday.
    (.day, 72_000, "CPU time since 18:32"),
    (.week, 72_000, "CPU time since 18:32"),
    (.day, 86_400, "CPU time over the last 24 hours"),
    (.day, 259_200, "CPU time over the last 24 hours"),
    (.week, 259_200, "CPU time since 25 Dec"),
    (.week, 604_800, "CPU time over the last 7 days"),
    (.day, 691_200, "CPU time over the last 24 hours"),
    (.week, 691_200, "CPU time over the last 7 days"),
]

@Test(arguments: titles)
func theTitleNamesTheTimeThatThereIsARecordOf(period: HogsPeriod, age: Double, title: String) {
    #expect(processes(period, began: age)?.title == title)
}

@Test func theHeaderOfTheChartSaysWhatABarIs() {
    #expect(processes(.day)?.chartTitle == "By hour")
    #expect(processes(.day)?.chartLabel == "CPU use by hour")
    #expect(processes(.week)?.chartTitle == "By 8 hours")
    #expect(processes(.week)?.chartLabel == "CPU use by 8 hours")
}

@Test func aRowSaysItsNameItsAppItsCPUTimeAndItsMemory() {
    let rows = processes(
        .day, [hog("loom"), hog("weft", app: nil, minutes: 0.4, bytes: 92_274_688)])?
        .rows
    #expect(rows?.map(\.name) == ["loom", "weft"])
    #expect(rows?.map(\.app) == ["Loom", ""])
    #expect(rows?.map(\.cpuTime) == ["1 h 41 min", "< 1 min"])
    #expect(rows?.map(\.memory) == ["1.2 GB", "88 MB"])
}

/// An hour without any row has no bar, one with rows in which the process was not has the lowest.
@Test func theBarsAreScaledToTheBusiestStretchOfTheirOwnRow() throws {
    let hasRows = [false, true, true, true]
    let rows = try #require(
        processes(
            .day, hasRows: hasRows,
            [hog("loom", byStretch: [0, 0, 20, 80]), hog("weft", byStretch: [0, 3, 0, 0])]
        )?.rows)
    #expect(rows.map(\.bars) == [[nil, 0, 0.25, 1], [nil, 1, 0, 0]])
}

@Test func beforeTheFirstAnswerThereIsNoList() {
    let content = HogsContent(list: .processes, period: .day, day: nil, isLit: true, clock: clock)
    #expect(content.processes == nil)
}

@Test func theLastBarIsLitWhileThereIsData() {
    #expect(processes()?.isLit == true)
    #expect(processes(isLit: false)?.isLit == false)
}

@Test func thePretendStatesSayWhatTheirFramesSay() throws {
    let day = try #require(HogsScene.processes.content.processes)
    #expect(day.title == "CPU time over the last 24 hours")
    #expect(day.rows.count == 12)
    #expect(day.rows.first?.cpuTime == "1 h 41 min")
    #expect(day.rows.first?.memory == "1.2 GB")
    #expect(day.rows.map(\.bars.count) == Array(repeating: 24, count: 12))

    let week = try #require(HogsScene.sevenDays.content.processes)
    #expect(week.title == "CPU time over the last 7 days")
    #expect(week.chartTitle == "By 8 hours")
    #expect(week.rows.map(\.bars.count) == Array(repeating: 21, count: 12))

    let first = try #require(HogsScene.firstDay.content.processes)
    #expect(first.title == "CPU time since 13:44")
    #expect(first.rows.count == 7)
    #expect(first.rows.first?.bars == Array(repeating: nil, count: 23) + [1])
}

@Test func theTooltipOfAProcessIsItsWholeName() {
    let name = "com.acme.loom.WebContent.of-a-very-long-shuttle"
    #expect(processes(.day, [hog(name)])?.rows.map(\.tooltip) == [name])
}
