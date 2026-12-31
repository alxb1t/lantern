import Foundation
import LanternPretend
import Testing

@testable import LanternKit

/// Below 100 with one decimal, from 100 on as a whole number (plan 10, D10). 99.96 would be `100.0` with one decimal:
/// it is `100`.
@Test(arguments: [
    (0.0, "0.0"), (4.3, "4.3"), (18.9, "18.9"), (99.9, "99.9"), (99.94, "99.9"), (99.96, "100"),
    (100, "100"), (142.3, "142"), (188.7, "189"),
])
func aLoadIsWritten(load: Double, words: String) {
    #expect(Load.words(for: load) == words)
}

/// Each place that writes a load.
@Test func everyScreenWritesALoadInTheSameWay() throws {
    let end = Date(timeIntervalSince1970: 1_798_714_800)
    let load = Load(oneMinute: 142.3, fiveMinutes: 1, fifteenMinutes: 1, cores: 10)
    let peak = Peak(
        stretch: DateInterval(start: end - 1_200, end: end - 600), load: 188.7, cores: 10,
        goesOn: false)
    let day = LoadDay(
        rows: [Minute(start: end - 1_200, end: end - 600, load: 188.7, cores: 10)], peaks: [peak],
        at: end, cores: 10)
    let now = Now(date: end, load: load, levelSince: end, isOnMains: true)
    let choice = try #require(day.choice(after: .peak(peak.stretch.start), from: nil))

    let content = LoadContent(day, now, clock: PopoverScene.clock, choice: choice)
    let notice = Notice(
        overload: load, lasted: .seconds(300), heaviest: nil, stretch: peak.stretch)
    let popover = PopoverContent(Overview(now: now), clock: PopoverScene.clock)

    #expect(content.figure?.number == "142")
    #expect(content.chart.peaks.map(\.words) == ["189"])
    #expect(content.chart.sentence.contains("189 at "))
    #expect(content.chart.pointerWords(ofBar: 142).hasSuffix("load 189"))
    #expect(content.selection?.detail.hasSuffix("up to 189") == true)
    #expect(popover.rows.first?.value.first?.text == "142")
    #expect(notice.text == "Load 142 on 10 cores.")
}
