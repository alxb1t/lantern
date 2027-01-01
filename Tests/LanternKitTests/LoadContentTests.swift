import Foundation
import LanternPretend
import Testing

@testable import LanternKit

/// Eleven in Greenwich, a full minute, and the clock of the trials.
private let end = Date(timeIntervalSince1970: 1_798_714_800)
private let clock = ClockStyle(has24Hours: true, timeZone: .gmt)

/// A row, in seconds before the end of the chart.
private func row(_ seconds: ClosedRange<Double>, _ load: Double) -> Minute {
    Minute(
        start: end - seconds.upperBound, end: end - seconds.lowerBound, load: load, cores: 10)
}

private func load(_ oneMinute: Double) -> Load {
    Load(oneMinute: oneMinute, fiveMinutes: 1, fifteenMinutes: 1, cores: 10)
}

private func day(
    _ rows: [Minute] = [], peaks: [Peak] = [], now: Load? = load(2), at moment: Date = end,
    began: Date? = end - 1_000_000, cpu: [String: Duration] = [:], cores: Int? = 10
) -> LoadDay {
    LoadDay(
        rows: rows, peaks: peaks, at: moment, now: now, cores: cores, historyBegan: began,
        cpuTimes: cpu)
}

private func now(
    _ oneMinute: Double = 4.3, processes: [ProcessUse] = []
) -> Now {
    Now(
        date: end, load: load(oneMinute), levelSince: end, isOnMains: true, processes: processes)
}

private func use(_ name: String, percent: Double, app: String? = nil, bytes: Int = 41_943_040)
    -> ProcessUse
{
    ProcessUse(
        name: name, app: app, cpuTime: .seconds(percent), over: .seconds(100),
        residentBytes: bytes)
}

/// The bars that have a load, by their place.
private func bars(_ day: LoadDay) -> [Int: Double] {
    Dictionary(
        uniqueKeysWithValues: day.loads.enumerated().compactMap { place, load in
            load.map { (place, $0) }
        })
}

@Test func theBarsAreTenMinutesThatEndAtTheLastWholeMinute() {
    let made = day(
        [row(600...660, 3), row(660...720, 5), row(0...60, 1)], now: nil, at: end + 59)

    #expect(made.end == end)
    #expect(made.loads.count == 144)
    #expect(bars(made) == [142: 5, 143: 1])
}

@Test func theLastBarHasTheLoadNowTooAndOnlyThenIsItLit() {
    #expect(bars(day([row(0...60, 1)], now: load(6))) == [143: 6])
    #expect(day(now: load(6)).isLit)
    #expect(!day([row(0...60, 1)], now: nil).isLit)
}

/// A minute asleep has no row, and no bar.
@Test func aTimeWithoutARowHasNoBar() {
    #expect(bars(day([row(1_200...1_260, 3)], now: nil)) == [141: 3])
}

@Test func theNumberOfAPeakStandsOverItsHighestBar() {
    let peak = Peak(
        stretch: DateInterval(start: end - 1_500, end: end - 600), load: 189, cores: 10,
        goesOn: false)
    let chart = DayChart(
        day([row(1_200...1_800, 140), row(600...1_200, 189)], peaks: [peak], now: nil),
        clock: clock)

    #expect(
        chart.peaks == [
            DayChart.PeakMark(
                bar: 142, load: 189, words: "189", stretch: peak.stretch, isChosen: false)
        ])
}

@Test func theAxisNamesEveryThirdHourAsTheSystemWritesIt() {
    // Eleven in Greenwich: twelve was 23 hours ago.
    let chart = DayChart(day(), clock: clock)
    #expect(
        chart.ticks.map(\.words) == [
            "12:00", "15:00", "18:00", "21:00", "00:00", "03:00", "06:00", "09:00",
        ])
    #expect(chart.ticks.first?.place == 3_600.0 / 86_400)

    let twelve = DayChart(day(), clock: ClockStyle(has24Hours: false, timeZone: .gmt))
    #expect(
        twelve.ticks.map(\.words) == [
            "12 PM", "3 PM", "6 PM", "9 PM", "12 AM", "3 AM", "6 AM", "9 AM",
        ])
}

@Test func theChartSaysWhenTheHistoryStartedOnTheFirstDay() {
    #expect(
        DayChart(day(began: end - 2_880), clock: clock).historyNote
            == "History starts today at 10:12.")
    #expect(DayChart(day(began: end - 2_880), clock: clock).historyBar == 139)
    // Yesterday, and nothing at all.
    #expect(DayChart(day(began: end - 50_000), clock: clock).historyNote == nil)
    #expect(DayChart(day(began: nil), clock: clock).historyNote == nil)
}

@Test(arguments: [
    (2_880.0, "CPU, 48 min"), (3_599, "CPU, 59 min"), (3_600, "CPU, 1 h"), (18_000, "CPU, 5 h"),
    (86_399, "CPU, 23 h"), (86_400, "CPU, 24 h"), (900_000, "CPU, 24 h"), (10, "CPU, 1 min"),
])
func theHeaderNamesTheSpanThatExists(age: Double, title: String) {
    #expect(LoadContent(day(began: end - age), nil, clock: clock).cpuOfDayTitle == title)
}

@Test func theCPUTimeIsWrittenInHoursAndMinutes() {
    let processes = ["loom", "weaver", "bobbin", "warp", "heddle"].map { use($0, percent: 5) }
    let cpu: [String: Duration] = [
        "loom": .seconds(2_280), "weaver": .seconds(3_720), "bobbin": .seconds(59),
        "warp": .seconds(6_060),
    ]

    let content = LoadContent(day(cpu: cpu), now(processes: processes), clock: clock)

    #expect(
        content.rows.map(\.cpuOfDay) == [
            "38 min", "1 h 02 min", "< 1 min", "1 h 41 min", "< 1 min",
        ])
}

@Test func theRowsAreThoseOfOnePercentAndMoreAndNoMoreThanFifteen() {
    let many = (1...20).map { use("loom-\($0)", percent: 30) }
    #expect(LoadContent(day(), now(processes: many), clock: clock).rows.count == 15)

    let few = [
        use("com.acme.loom", percent: 24.4, app: "Loom Studio", bytes: 1_288_490_189),
        use("weaver", percent: 1), use("bobbin", percent: 0.9),
    ]
    let content = LoadContent(day(), now(processes: few), clock: clock)

    #expect(content.rows.map(\.name) == ["com.acme.loom", "weaver"])
    #expect(content.rows.map(\.app) == ["Loom Studio", ""])
    #expect(content.rows.map(\.cpu) == ["24%", "1%"])
    #expect(content.rows.map(\.memory) == ["1.2 GB", "40 MB"])
}

@Test(arguments: [(4.3, "4.3", "calm"), (70, "70.0", "busy"), (189, "189", "overloaded")])
func theFigureIsTheLoadNowWithItsLevel(load: Double, number: String, level: String) throws {
    let figure = try #require(LoadContent(day(), now(load), clock: clock).figure)

    #expect(figure.number == number)
    #expect(figure.level == level)
    #expect(figure.words == "load now, against 10 cores")
    #expect(figure.mark == (level == "overloaded" ? .watch : nil))
}

@Test func withoutDataTheFigureIsGoneAndTheChartKeepsItsHistory() {
    let content = LoadContent(day([row(0...60, 3)], now: nil), nil, clock: clock)

    #expect(content.figure == nil)
    #expect(content.rows.isEmpty)
    #expect(content.chart.loads[143] == 3)
    #expect(!content.chart.isLit)
}

@Test func voiceOverSaysTheChartInOneSentence() {
    func peak(_ ago: Double, _ load: Double) -> Peak {
        Peak(
            stretch: DateInterval(start: end - ago, end: end - ago + 300), load: load, cores: 10,
            goesOn: false)
    }
    func sentence(_ peaks: [Peak]) -> String {
        let rows = peaks.map {
            Minute(start: $0.stretch.start, end: $0.stretch.end, load: $0.load, cores: 10)
        }
        return DayChart(day(rows, peaks: peaks), clock: clock).sentence
    }

    #expect(sentence([]) == "Load, last 24 hours. No peaks.")
    #expect(sentence([peak(3_600, 142)]) == "Load, last 24 hours. One peak: 142 at 10:00.")
    #expect(
        sentence([peak(49_920, 142), peak(1_140, 189)])
            == "Load, last 24 hours. Two peaks: 142 at 21:08, 189 at 10:41.")
}

// Through the engine.

private let programs = [
    PretendProgram(id: 20, path: "/opt/acme/bin/loom", cores: 0.5, residentBytes: 8_388_608)
]

@Test func theDayOfAnEngineHasItsRowsAndItsCPUTimes() async throws {
    let trial = try await EngineTrial(load: { _ in 3 }, processes: { programs.running(at: $0) })
    await trial.run(for: .seconds(1_200))

    let made = await trial.engine.loadDay

    #expect(made.end == trial.time.now.date)
    #expect(bars(made) == [142: 3, 143: 3])
    #expect(made.cores == 10)
    #expect(made.historyBegan == trial.time.now.date - 1_200)
    #expect(made.cpuTimes == ["loom": .seconds(600)])
    #expect(made.isLit)
}

@Test func beforeTheFirstReadingTheDayIsEmpty() async throws {
    let trial = try await EngineTrial()

    let made = await trial.engine.loadDay

    #expect(bars(made) == [:])
    #expect(made.cores == nil)
    #expect(made.historyBegan == nil)
    #expect(!made.isLit)
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func theViewFollowsTheNumberAtEachReadingAndTheChartAtEachRow() async throws {
    let trial = try await EngineTrial(
        load: { 2 + $0 / .seconds(50) }, processes: { programs.running(at: $0) })
    await trial.engine.setScreenOpen(true)
    let shown = Shown()
    let following = Task {
        await LoadSession(AppEngine { trial.engine }, clock: { clock }) { shown.all.append($0) }
            .follow()
    }
    while shown.all.isEmpty { try await Task.sleep(for: .milliseconds(5)) }
    #expect(shown.all.first?.figure == nil)

    await trial.run(for: .seconds(50))
    while shown.all.last?.figure?.number != "3.0" { try await Task.sleep(for: .milliseconds(5)) }
    let opened = try #require(shown.all.last)
    #expect(opened.rows.map(\.name) == ["loom"])

    await trial.run(for: .seconds(5))
    while shown.all.last?.figure?.number != "3.1" { try await Task.sleep(for: .milliseconds(5)) }
    #expect(shown.all.last?.chart == opened.chart)

    await trial.run(for: .seconds(20))
    while shown.all.last?.chart == opened.chart { try await Task.sleep(for: .milliseconds(5)) }

    following.cancel()
    await following.value
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func withoutAnEngineTheViewHasNoData() async {
    struct Refused: Error {}
    let shown = Shown()

    let session = LoadSession(
        AppEngine { throw Refused() }, clock: { clock }, show: { shown.all.append($0) })
    await session.follow()

    #expect(shown.all.map(\.figure) == [nil])
}

@MainActor
private final class Shown {
    var all: [LoadContent] = []
}

// The pretend views, held against the words of their frames.

/// The words of one part of a frame, each cell and each text by itself.
private func words(_ frame: String, from start: String, to end: String) throws -> [String] {
    let file = designFolder.appending(path: "html/\(frame).dark.html")
    let page = try String(contentsOf: file, encoding: .utf8)
    let part = page[try #require(page.range(of: start)).lowerBound...]
    return part[..<(try #require(part.range(of: end)).upperBound)]
        .matches(of: />([^<>\n]+)</).map { String($0.output.1) }
}

@Test(arguments: LoadScene.allCases)
func thePretendViewSaysTheWordsOfItsFrame(scene: LoadScene) throws {
    let content = scene.content
    func table(_ title: String, _ rows: [LoadContent.Row]) -> [String] {
        [
            title, LoadContent.appTitle, LoadContent.cpuTitle, content.cpuOfDayTitle,
            LoadContent.memoryTitle,
        ] + rows.flatMap { [$0.name, $0.app, $0.cpu, $0.cpuOfDay, $0.memory] }
    }

    // The list of then, when there is one, and that of now.
    let then = content.selection?.rows.map { table(LoadContent.thenTitle, $0) } ?? []
    let lists = try words(scene.frame, from: "<table", to: "</main>")
    #expect(then + table(LoadContent.nowTitle, content.rows) == lists)

    let figure = try words(scene.frame, from: "</header>", to: "<div id=\"load\"")
    #expect(
        figure
            == (content.figure.map { [$0.number, $0.level, $0.words] } ?? [LoadContent.noData]))

    let chart = try words(scene.frame, from: "<div id=\"load\"", to: "<table")
    let ticks = content.chart.ticks.map(\.words)
    let line = content.selection.map { selection in
        [selection.title, selection.detail]
            + (selection.isOverloaded ? [LoadContent.Selection.overloaded] : [])
            + [LoadContent.clearTitle]
    }
    // A day without an overload has no line, and so nothing that stands at it (plan 10, D5 and D6).
    let limit = [.firstDay, .noData, .noRecord].contains(scene) ? [] : ["130"]
    #expect(
        chart
            == limit + ticks + ["now"] + content.chart.peaks.map(\.words)
            + [content.chart.historyNote].compactMap(\.self) + (line ?? []))
}

/// The two buttons of a frame are dimmed where there is no peak to go to.
@Test(arguments: LoadScene.allCases)
func thePretendViewHasTheButtonsOfItsFrame(scene: LoadScene) throws {
    let file = designFolder.appending(path: "html/\(scene.frame).dark.html")
    let page = try String(contentsOf: file, encoding: .utf8)
    let dimmed = page.matches(of: /<button disabled [^>]*aria-label="(\w+) peak"/).map {
        String($0.output.1)
    }
    let selection = scene.content.selection
    // On the last peak of the day `›` leads nowhere. The frame of it draws it as the other all the same; the plan of
    // the iteration says that it is disabled.
    if scene == .peakSelected {
        #expect(selection?.hasPrevious == true && selection?.hasNext == false)
        return
    }
    #expect(dimmed.contains("Previous") == (selection.map { !$0.hasPrevious } ?? false))
    #expect(dimmed.contains("Next") == (selection.map { !$0.hasNext } ?? false))
}

@Test func theTooltipOfARowIsTheWholeNameOfItsProcess() {
    let name = "com.acme.loom.WebContent.of-a-very-long-shuttle"
    let content = LoadContent(day(), now(processes: [use(name, percent: 30)]), clock: clock)
    #expect(content.rows.map(\.tooltip) == [name])
}
