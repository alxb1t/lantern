import Foundation
import LanternPretend
import Testing

@testable import LanternKit

// Choosing a moment, through the engine, on a pretend day that stands in a real record in a folder of the test: the
// peaks of the frames, a sleep, and a time before the history.

/// 14:32 in Greenwich, a full minute.
private let today = Date(timeIntervalSince1970: 1_798_727_520)
private let clock = ClockStyle(has24Hours: true, timeZone: .gmt)

/// A time of the day that ends now: after 14:32 it is yesterday.
private func at(_ hour: Int, _ minute: Int) -> Date {
    let date = today - Double((14 * 60 + 32 - hour * 60 - minute) * 60)
    return date > today ? date - 86_400 : date
}

/// The bar of the chart that holds this time.
private func bar(_ hour: Int, _ minute: Int) -> Int {
    Int(at(hour, minute).timeIntervalSince(today - 86_400) / 600)
}

private typealias Program = (name: String, app: String, cores: Double)

private let atTheHighPeak: [Program] = [
    ("swiftpm-testing-helper", "Swift", 1.12), ("WindowServer", "macOS", 0.29),
    ("zed", "Zed", 0.204), ("ecosystemd", "macOS", 0.2), ("ecosystemanalyticsd", "macOS", 0.1),
    ("trustd", "macOS", 0.06),
]

extension Engine {
    /// A row for each minute from 16:00 of yesterday to now, but for the two hours from 04:00 in which the Mac slept.
    fileprivate func keepTheDayOfTheFrames() throws {
        let asleep = DateInterval(start: at(4, 0), end: at(6, 0))
        var start = at(16, 0)
        while start < today {
            defer { start += 60 }
            if asleep.start == start { try record.add(asleep: asleep) }
            if start >= asleep.start, start < asleep.end { continue }
            let low = start >= at(21, 8) && start < at(21, 19)
            let high = start >= at(10, 41) && start < at(10, 57)
            let load =
                low
                ? (start == at(21, 10) ? 142 : 135)
                : high ? (start == at(10, 45) ? 189 : 140) : 2.4
            var usage = Usage(over: .seconds(60))
            let programs: [Program] = high ? atTheHighPeak : [("loom", "Loom", 0.05)]
            for program in programs {
                usage.add(
                    program.name, app: program.app, cpuTime: .seconds(60 * program.cores),
                    residentBytes: 41_943_040)
            }
            try record.add(
                Minute(
                    start: start, end: start + 60, load: load, cores: 10,
                    overload: low || high ? DateInterval(start: start, duration: 60) : nil), usage)
        }
    }
}

extension Engine {
    fileprivate func keepSleep(_ stretch: DateInterval) throws { try record.add(asleep: stretch) }

    /// The day cannot be read without the names of the processes. A row without any is still written.
    fileprivate func renameNames(from old: String, to new: String) throws {
        try record.database.run("ALTER TABLE \(old) RENAME TO \(new)")
    }
}

/// What the view was told, in its order.
@MainActor
private final class Shown {
    var all: [LoadContent] = []
    var selection: LoadContent.Selection? { all.last?.selection }

    func wait(until isSo: (LoadContent) -> Bool) async throws {
        while !(all.last.map(isSo) ?? false) { try await Task.sleep(for: .milliseconds(5)) }
    }
}

/// A view on that day, followed until the trial ends.
@MainActor
private final class Trial {
    let engine: EngineTrial
    let session: LoadSession
    let shown = Shown()
    private var following: Task<Void, Never>?

    init(load: @escaping @Sendable (Duration) -> Double? = { _ in 4.3 }, keepsDay: Bool = true)
        async throws
    {
        let engine = try await EngineTrial(time: PretendTime(date: today), load: load)
        if keepsDay { try await engine.engine.keepTheDayOfTheFrames() }
        self.engine = engine
        session = LoadSession(
            AppEngine { engine.engine }, clock: { clock }, show: { [shown] in shown.all.append($0) }
        )
        follow()
        try await shown.wait { _ in true }
    }

    func follow() {
        following = Task { [session] in await session.follow() }
    }

    func rest() async {
        following?.cancel()
        await following?.value
    }

    /// Lets so many seconds pass, and waits until the view has its bars.
    func run(for seconds: Double) async throws {
        let start = try #require(shown.all.last?.chart.start)
        await engine.run(for: .seconds(seconds))
        try await shown.wait { $0.chart.start >= start + seconds }
        await session.settled()
    }

    /// Takes the step, and waits for the answer of the engine.
    @discardableResult
    func take(_ step: LoadStep) async -> LoadContent.Selection? {
        session.take(step)
        await session.settled()
        return shown.selection
    }
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func aClickOnTheHighPeakGivesItsHeadingAndItsSixProcesses() async throws {
    let trial = try await Trial()

    let selection = try #require(await trial.take(.bar(bar(10, 45))))

    #expect(selection.title == "Peak, 10:41 to 10:57")
    #expect(selection.detail == "16 min, up to 189")
    #expect(selection.isOverloaded)
    #expect(
        selection.rows?.map(\.name) == atTheHighPeak.map(\.name))
    #expect(selection.rows?.first?.cpu == "112%")
    #expect(selection.rows?.first?.app == "Swift")
    #expect(selection.rows?.first?.cpuOfDay == "17 min")
    #expect(selection.rows?.first?.memory == "40 MB")
    // Back is the only way from the last peak of the day.
    #expect(selection.hasPrevious)
    #expect(!selection.hasNext)
    let chart = try #require(trial.shown.all.last?.chart)
    #expect(chart.chosen == bar(10, 45)...bar(10, 55))
    #expect(chart.peaks.map(\.isChosen) == [false, true])
    await trial.rest()
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func theButtonsGoFromPeakToPeak() async throws {
    let trial = try await Trial()
    await trial.take(.bar(bar(10, 45)))

    let first = try #require(await trial.take(.previousPeak))
    #expect(first.title == "Peak, 21:08 to 21:19")
    #expect(first.detail == "11 min, up to 142")
    #expect(first.rows?.map(\.name) == ["loom"])
    #expect(!first.hasPrevious)
    #expect(first.hasNext)

    #expect(await trial.take(.nextPeak)?.title == "Peak, 10:41 to 10:57")
    await trial.rest()
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func aClickElsewhereGivesTheBarAndLeftRightAndEscapeMoveAndClearIt() async throws {
    let trial = try await Trial()

    let clicked = try #require(await trial.take(.bar(bar(2, 5))))
    #expect(clicked.title == "02:02 to 02:12")
    #expect(clicked.detail == "load 2.4")
    #expect(!clicked.isOverloaded)
    #expect(clicked.rows?.map(\.name) == ["loom"])

    #expect(await trial.take(.earlierBar)?.title == "01:52 to 02:02")
    await trial.take(.laterBar)
    #expect(await trial.take(.laterBar)?.title == "02:12 to 02:22")
    // Escape.
    #expect(await trial.take(.clear) == nil)
    #expect(trial.shown.all.last?.chart.chosen == nil)
    await trial.rest()
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func aMomentAsleepAndOneBeforeTheHistorySaySoAndHaveNoList() async throws {
    let trial = try await Trial()

    let asleep = try #require(await trial.take(.bar(bar(4, 45))))
    #expect(asleep.title == "04:42 to 04:52")
    #expect(asleep.detail == "The Mac was asleep.")
    #expect(asleep.rows == nil)

    let before = try #require(await trial.take(.bar(bar(15, 25))))
    #expect(before.title == "15:22 to 15:32")
    #expect(before.detail == "No record for this time.")
    #expect(before.rows == nil)
    await trial.rest()
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func theLargeNumberStaysTheLoadNow() async throws {
    let trial = try await Trial()
    await trial.engine.run(for: .seconds(5))
    try await trial.shown.wait { $0.figure != nil }

    await trial.take(.bar(bar(10, 45)))

    #expect(trial.shown.all.last?.figure?.number == "4.3")
    await trial.rest()
}

/// Coming out of the Dock the choice is there. Leaving the view or closing the window takes it away.
@MainActor
@Test(.timeLimit(.minutes(2)))
func theChoiceOutlastsARestAndIsGoneWhenTheViewIsLeft() async throws {
    let trial = try await Trial()
    await trial.take(.bar(bar(10, 45)))

    await trial.rest()
    await trial.engine.run(for: .seconds(120))
    let told = trial.shown.all.count
    trial.follow()
    while trial.shown.all.count == told { try await Task.sleep(for: .milliseconds(5)) }
    await trial.session.settled()
    #expect(trial.shown.selection?.title == "Peak, 10:41 to 10:57")
    #expect(trial.shown.selection?.rows?.count == 6)

    trial.session.leave()
    #expect(trial.shown.selection == nil)
    #expect(trial.shown.all.last?.chart.chosen == nil)
    await trial.rest()
}

/// The chart moves on with each row. The choice stays at its time.
@MainActor
@Test(.timeLimit(.minutes(2)))
func theChoiceStaysAtItsTimeAndIsGoneWhenItHasLeftTheChart() async throws {
    let trial = try await Trial()
    await trial.take(.bar(0))
    #expect(trial.shown.selection?.title == "14:32 to 14:42")

    let start = try #require(trial.shown.all.last?.chart.start)
    await trial.engine.run(for: .seconds(60))
    try await trial.shown.wait { $0.chart.start > start }
    await trial.session.settled()
    #expect(trial.shown.selection?.title == "14:32 to 14:42")

    await trial.engine.run(for: .seconds(600))
    try await trial.shown.wait { $0.selection == nil }
    await trial.rest()
}

/// A row is written and the day after it cannot be read: that day says nothing of the peaks. The chosen one stays one,
/// and the next day that is read has it.
@MainActor
@Test(.timeLimit(.minutes(2)))
func aChosenPeakStaysOneWhenTheDayCannotBeReadOnce() async throws {
    let trial = try await Trial()
    // The first row of a day is written after a cleaning, which needs the names too.
    try await trial.run(for: 60)
    await trial.take(.bar(bar(10, 45)))

    try await trial.engine.engine.renameNames(from: "name", to: "gone")
    try await trial.run(for: 60)
    // The day was not read: it has no peak.
    #expect(trial.shown.all.last?.chart.peaks == [])
    #expect(trial.shown.selection?.title == "Peak, 10:41 to 10:57")

    try await trial.engine.engine.renameNames(from: "gone", to: "name")
    try await trial.run(for: 60)
    #expect(trial.shown.all.last?.chart.peaks.map(\.isChosen) == [false, true])
    #expect(trial.shown.selection?.title == "Peak, 10:41 to 10:57")
    #expect(trial.shown.selection?.detail == "16 min, up to 189")
    #expect(trial.shown.selection?.isOverloaded == true)
    await trial.rest()
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func aPeakThatGoesOnIsChosenWithItsNewEnd() async throws {
    let trial = try await Trial(load: { _ in 150 }, keepsDay: false)
    let start = try #require(trial.shown.all.last?.chart.start)
    await trial.engine.run(for: .seconds(300))
    try await trial.shown.wait { $0.chart.start >= start + 300 }
    let first = try #require(await trial.take(.bar(143)))
    #expect(first.title == "Peak, 14:32 to 14:37")

    await trial.engine.run(for: .seconds(120))
    try await trial.shown.wait { $0.selection?.title == "Peak, 14:32 to 14:39" }
    await trial.rest()
}

/// The heading tells of the time that was chosen, not of the bar that lies most over it now.
@MainActor
@Test(.timeLimit(.minutes(2)))
func theHeadingKeepsTheLoadOfItsOwnTimeWhenTheChartHasMovedOn() async throws {
    let trial = try await Trial(load: { $0 <= .seconds(600) ? 2.4 : 180 }, keepsDay: false)
    try await trial.run(for: 600)
    let chosen = try #require(await trial.take(.bar(143)))
    #expect(chosen.title == "14:32 to 14:42")
    #expect(chosen.detail == "load 2.4")

    try await trial.run(for: 120)

    #expect(trial.shown.selection?.title == "14:32 to 14:42")
    #expect(trial.shown.selection?.detail == "load 2.4")
    await trial.rest()
}

/// The history begins where the chosen ten minutes end: they stay without a record.
@MainActor
@Test(.timeLimit(.minutes(2)))
func aTimeBeforeTheHistoryStaysSoWhenTheChartHasMovedOn() async throws {
    let trial = try await Trial(keepsDay: false)
    try await trial.run(for: 600)
    let chosen = try #require(await trial.take(.bar(142)))
    #expect(chosen.title == "14:22 to 14:32")
    #expect(chosen.detail == "No record for this time.")

    try await trial.run(for: 60)

    #expect(trial.shown.selection?.title == "14:22 to 14:32")
    #expect(trial.shown.selection?.detail == "No record for this time.")
    #expect(trial.shown.selection?.rows == nil)
    await trial.rest()
}

/// The load now is higher than what stands in any row. The heading says what the bar shows, before the answer of the
/// engine and after it.
@MainActor
@Test(.timeLimit(.minutes(2)))
func theLastBarIsNamedWithTheLoadNowThatItShows() async throws {
    let trial = try await Trial(load: { $0 <= .seconds(60) ? 2.4 : 90 }, keepsDay: false)
    await trial.rest()
    // As with a window open: the load is read every 5 seconds.
    await trial.engine.engine.setScreenOpen(true)
    await trial.engine.run(for: .seconds(90))
    let told = trial.shown.all.count
    trial.follow()
    try await trial.shown.wait { _ in trial.shown.all.count > told }
    #expect(trial.shown.all.last?.chart.loads[143] == 90)

    trial.session.take(.bar(143))
    #expect(trial.shown.selection?.detail == "load 90.0")
    await trial.session.settled()
    #expect(trial.shown.selection?.detail == "load 90.0")
    await trial.rest()
}

/// The load now is in the last bar only until the chart moves on. From then the heading says what the rows of its time
/// say.
@MainActor
@Test(.timeLimit(.minutes(2)))
func theLoadOfTheLastBarIsThatOfItsRowsOnceTheChartHasMovedOn() async throws {
    let trial = try await Trial(load: { $0 <= .seconds(60) ? 2.4 : 90 }, keepsDay: false)
    await trial.rest()
    await trial.engine.engine.setScreenOpen(true)
    await trial.engine.run(for: .seconds(90))
    let told = trial.shown.all.count
    trial.follow()
    try await trial.shown.wait { _ in trial.shown.all.count > told }
    let chosen = try #require(await trial.take(.bar(143)))
    #expect(chosen.detail == "load 90.0")

    try await trial.run(for: 60)

    #expect(trial.shown.selection?.title == chosen.title)
    #expect(trial.shown.selection?.detail == "load 2.4")
    await trial.rest()
}

/// The last bar before there is a row has the load now. Once the chart has moved on there is no record of its time.
@MainActor
@Test(.timeLimit(.minutes(2)))
func theLastBarWithoutARowSaysSoOnceTheChartHasMovedOn() async throws {
    let trial = try await Trial(keepsDay: false)
    await trial.engine.run(for: .seconds(5))
    try await trial.shown.wait { $0.figure != nil }
    let chosen = try #require(await trial.take(.bar(143)))
    #expect(chosen.title == "14:22 to 14:32")
    #expect(chosen.detail == "load 4.3")

    try await trial.run(for: 60)

    #expect(trial.shown.selection?.title == "14:22 to 14:32")
    #expect(trial.shown.selection?.detail == "No record for this time.")
    #expect(trial.shown.selection?.rows == nil)
    await trial.rest()
}

/// The same just after a sleep.
@MainActor
@Test(.timeLimit(.minutes(2)))
func theLastBarOfASleepSaysSoOnceTheChartHasMovedOn() async throws {
    let trial = try await Trial(keepsDay: false)
    try await trial.engine.engine.keepSleep(DateInterval(start: at(14, 22), end: today))
    await trial.engine.run(for: .seconds(5))
    try await trial.shown.wait { $0.figure != nil }
    let chosen = try #require(await trial.take(.bar(143)))
    #expect(chosen.detail == "load 4.3")

    try await trial.run(for: 60)

    #expect(trial.shown.selection?.title == "14:22 to 14:32")
    #expect(trial.shown.selection?.detail == "The Mac was asleep.")
    #expect(trial.shown.selection?.rows == nil)
    await trial.rest()
}

/// The chart moves on before the engine has answered: the line keeps its words until the answer is there.
@MainActor
@Test(.timeLimit(.minutes(2)))
func theLineKeepsItsWordsWhileTheFirstAnswerIsAwaited() async throws {
    let engine = try await EngineTrial(time: PretendTime(date: today), load: { _ in 4.3 })
    let shown = Shown()
    let gate = Gate()
    let session = LoadSession(
        AppEngine { engine.engine }, clock: { clock }, ask: { await gate.ask($0) },
        show: { shown.all.append($0) })
    let following = Task { await session.follow() }
    try await shown.wait { _ in true }
    await engine.run(for: .seconds(5))
    try await shown.wait { $0.figure != nil }
    session.take(.bar(143))
    #expect(shown.selection?.detail == "load 4.3")
    let start = try #require(shown.all.last?.chart.start)

    await engine.run(for: .seconds(60))
    try await shown.wait { $0.chart.start > start }
    #expect(shown.selection?.detail == "load 4.3")

    // The newest question is answered: the time has no row, and the chart has moved on.
    while gate.count < 2 {
        try Task.checkCancellation()
        await Task.yield()
    }
    for place in 0..<(gate.count - 1) { gate.answer(place, "old") }
    gate.answer(gate.count - 1, "new", silence: .noRecord)
    await session.settled()
    #expect(shown.selection?.detail == "No record for this time.")
    following.cancel()
    await following.value
}

/// What was said before the view was left is not taken to be on screen still: all is told anew.
@MainActor
@Test(.timeLimit(.minutes(2)))
func afterTheViewWasLeftAllIsToldAnew() async throws {
    let trial = try await Trial()
    await trial.rest()
    trial.session.leave()
    let told = trial.shown.all.count

    trial.follow()

    try await trial.shown.wait { _ in trial.shown.all.count > told }
    await trial.rest()
}

/// The load of a choice is the highest of the rows of its stretch.
@MainActor
@Test(.timeLimit(.minutes(2)))
func theAnswerOfTheEngineHasTheHighestLoadOfItsStretch() async throws {
    let engine = try await EngineTrial(time: PretendTime(date: today))
    try await engine.engine.keepTheDayOfTheFrames()

    let answer = await engine.engine.answer(
        to: LoadChoice(stretch: DateInterval(start: at(10, 32), end: at(10, 42)), isPeak: false))
    #expect(answer.load == 140)
    let asleep = await engine.engine.answer(
        to: LoadChoice(stretch: DateInterval(start: at(4, 42), end: at(4, 52)), isPeak: false))
    #expect(asleep.load == nil)
}

/// Answers that the test gives when and in which order it likes.
@MainActor
private final class Gate {
    private var waiting: [(LoadChoice, CheckedContinuation<LoadAnswer, Never>)] = []
    var count: Int { waiting.count }

    func ask(_ choice: LoadChoice) async -> LoadAnswer {
        await withCheckedContinuation { waiting.append((choice, $0)) }
    }

    /// Answers the one that was asked in this place, with a process of this name.
    func answer(_ place: Int, _ name: String, silence: Silence? = nil) {
        let (choice, continuation) = waiting[place]
        let use = ProcessUse(
            name: name, app: nil, cpuTime: .seconds(1), over: .seconds(2), residentBytes: 1_048_576)
        continuation.resume(
            returning: LoadAnswer(choice: choice, silence: silence, processes: [use]))
    }
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func theAnswerOfAnOlderChoiceNeverTakesThePlaceOfANewerOne() async throws {
    let engine = try await EngineTrial(time: PretendTime(date: today))
    try await engine.engine.keepTheDayOfTheFrames()
    let shown = Shown()
    let gate = Gate()
    let session = LoadSession(
        AppEngine { engine.engine }, clock: { clock }, ask: { await gate.ask($0) },
        show: { shown.all.append($0) })
    let following = Task { await session.follow() }
    try await shown.wait { _ in true }

    session.take(.bar(bar(2, 5)))
    // The choice shows at once, before there is an answer.
    #expect(shown.selection?.title == "02:02 to 02:12")
    #expect(shown.selection?.rows == nil)
    while gate.count < 1 {
        try Task.checkCancellation()
        await Task.yield()
    }
    gate.answer(0, "first")
    try await shown.wait { $0.selection?.rows != nil }

    session.take(.laterBar)
    // While an answer is awaited the list stays.
    #expect(shown.selection?.rows?.map(\.name) == ["first"])
    while gate.count < 2 {
        try Task.checkCancellation()
        await Task.yield()
    }
    session.take(.laterBar)
    while gate.count < 3 {
        try Task.checkCancellation()
        await Task.yield()
    }
    gate.answer(2, "third")
    try await shown.wait { $0.selection?.rows?.map(\.name) == ["third"] }
    gate.answer(1, "second")
    await session.settled()

    #expect(shown.selection?.title == "02:22 to 02:32")
    #expect(shown.selection?.rows?.map(\.name) == ["third"])
    following.cancel()
    await following.value
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func anEngineThatWasRefusedBreaksNothing() async {
    struct Refused: Error {}
    let shown = Shown()
    let session = LoadSession(
        AppEngine { throw Refused() }, clock: { clock }, show: { shown.all.append($0) })
    await session.follow()

    session.take(.bar(3))
    await session.settled()
    #expect(shown.selection?.detail == "No record for this time.")
    #expect(shown.selection?.rows == nil)
    session.take(.laterBar)
    session.take(.previousPeak)
    session.take(.clear)
    await session.settled()
    #expect(shown.selection == nil)
}

@Test func thePointerSaysTheTimeAndTheLoadOfABar() {
    let end = today
    let day = LoadDay(
        rows: [Minute(start: end - 600, end: end, load: 1.1, cores: 10)], at: end)
    let chart = DayChart(day, clock: clock)

    #expect(chart.pointerWords(ofBar: 143) == "14:22, load 1.1")
    // Asleep and before the history there is no load to say.
    #expect(chart.pointerWords(ofBar: 3) == "15:02")
}
