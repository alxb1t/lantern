import Foundation
import Testing

@testable import LanternKit

private let clock = ClockStyle(has24Hours: true, timeZone: .gmt)

/// Noon of a day.
private func noon(_ day: Int, in timeZone: TimeZone = .gmt) -> Date {
    Day(number: day).start(in: timeZone) + 12 * 3_600
}

private let now = noon(20_261_226)
private let today = Day(number: 20_261_226)

private func battery(_ percent: Int) -> Dated<Battery> {
    Dated(Battery(cycles: 244, capacityPercent: percent, condition: "Normal"), date: now)
}

private func drive(_ selfTest: String?) -> Dated<Drive> {
    Dated(Drive(selfTest: selfTest, log: nil), date: now)
}

private func heat(_ seconds: Double) -> Dated<Heat> {
    Dated(Heat(state: .nominal, degrees: nil, secondsAboveNominal: seconds), date: now)
}

private func memory(_ seconds: Double?) -> Dated<MemoryUse> {
    Dated(MemoryUse(pressure: .normal, memory: nil, secondsAboveNormal: seconds), date: now)
}

/// The day so long ago, with what was read on it.
private func day(_ ago: Int, _ health: Health = Health(), reports: Int? = nil) -> HealthDay {
    HealthDay(day: today.adding(days: -ago), health: health, crashReports: reports)
}

private func trend(
    _ value: HealthValue, _ days: [HealthDay], at moment: Date = now,
    clock style: ClockStyle = clock
) -> HealthTrend? {
    HealthTrend(of: value, in: HealthHistory(days: days), now: moment, clock: style)
}

/// Every day of a year, the oldest first, with all values.
private let year: [HealthDay] = (0..<365).reversed().map {
    day(
        $0,
        Health(
            battery: battery(80), drive: drive("Verified"), heat: heat(60), memory: memory(120)),
        reports: 1)
}

@Test(arguments: [HealthValue.battery, .drive, .heat, .memory, .crashes])
func aPretendYearGives52Marks(value: HealthValue) throws {
    let made = try #require(trend(value, year))
    #expect(made.marks.count == 52)
    #expect(made.age == .months(left: "Dec 2025"))
}

@Test(arguments: [HealthValue.battery, .drive, .heat, .memory, .crashes])
func aPretendFirstDayGivesOneMark(value: HealthValue) throws {
    let made = try #require(trend(value, [year[364]]))
    #expect(made.marks.count == 1)
    #expect(made.age == .firstDay)
}

@Test func theDiskAndAValueWithoutAReadingHaveNoTrend() {
    #expect(trend(.disk, year) == nil)
    for value in HealthValue.allCases {
        #expect(trend(value, []) == nil)
        #expect(trend(value, [day(0)]) == nil)
    }
    #expect(trend(.drive, [day(0, Health(drive: drive(nil)))]) == nil)
    #expect(trend(.memory, [day(0, Health(memory: memory(nil)))]) == nil)
}

@Test func theBatteryTakesTheLastReadingOfEachWeek() {
    // Nine weeks old. The week before this one has two readings, and the one before that has none.
    let days = [(60, 90), (13, 84), (8, 83), (6, 82), (0, 81)].map {
        day($0.0, Health(battery: battery($0.1)))
    }
    #expect(
        trend(.battery, days)?.marks
            == .line(
                [.init(ago: 8, value: 90), .init(ago: 1, value: 83), .init(ago: 0, value: 81)],
                limit: 80))
}

@Test func inTheFirstWeeksTheBatteryHasAPointForEachDay() throws {
    let days = [(6, 82), (5, 82), (0, 80)].map { day($0.0, Health(battery: battery($0.1))) }
    let made = try #require(trend(.battery, days))
    #expect(made.age == .firstWeeks(days: 7, first: "20 Dec"))
    #expect(
        made.marks
            == .line(
                [.init(ago: 6, value: 82), .init(ago: 5, value: 82), .init(ago: 0, value: 80)],
                limit: 80))
}

@Test(arguments: [(55, false), (56, true)])
func from8WeeksOnTheMarksStandUnderMonths(days: Int, hasMonths: Bool) throws {
    let made = try #require(
        trend(.battery, [day(days - 1, Health(battery: battery(80))), year[364]]))
    #expect(
        made.age
            == (hasMonths ? .months(left: "Dec 2025") : .firstWeeks(days: 55, first: "2 Nov")))
}

@Test func theSSDHasATickForAWeekInWhichEveryTestWasVerified() {
    // Four weeks, the oldest first: well, not at all read, failed once, well.
    let days = [(22, "Verified"), (8, "Failing"), (7, "Verified"), (0, "Verified")].map {
        day($0.0, Health(drive: drive($0.1)))
    }
    #expect(trend(.drive, days)?.marks == .ticks([true, false, false, true]))
}

@Test func heatAndMemoryTakeTheSumOfTheWeekInHours() {
    let days = [
        day(15, Health(heat: heat(3_600), memory: memory(7_200))),
        day(1, Health(heat: heat(1_800), memory: memory(nil))),
        day(0, Health(heat: heat(5_400), memory: memory(nil))),
    ]
    #expect(trend(.heat, days)?.marks == .hours([1, nil, 2]))
    // A day on which nobody counted has no figure.
    #expect(trend(.memory, days)?.marks == .hours([2, nil, nil]))
}

@Test func theCrashReportsOfAWeekAreAddedUp() throws {
    // As the record has them on the first day: 30 days back.
    let days = (0...30).reversed().map { day($0, reports: $0 == 30 || $0 < 2 ? 2 : 0) }
    let made = try #require(trend(.crashes, days))
    #expect(made.marks == .reports([2, 0, 0, 0, 4]))
    #expect(made.age == .firstWeeks(days: 31, first: "26 Nov"))
}

@Test func aDayAheadOfTodayIsLeftOut() {
    // Somebody set the clock back.
    let days = [day(0, Health(battery: battery(80))), day(-3, Health(battery: battery(50)))]
    #expect(trend(.battery, days)?.marks == .line([.init(ago: 0, value: 80)], limit: 80))
    #expect(trend(.battery, [day(-3, Health(battery: battery(50)))]) == nil)
}

@Test func aDayBeforeTheYearIsLeftOut() {
    let days = [day(364, Health(battery: battery(90))), day(363, Health(battery: battery(89)))]
    #expect(trend(.battery, days)?.marks == .line([.init(ago: 51, value: 89)], limit: 80))
}

/// Weeks are counted in days of the calendar: over the change to summer time, the change of a year and a leap day.
@Test(arguments: [
    (20_270_329, 20_270_322, 20_270_323), (20_270_103, 20_261_227, 20_261_228),
    (20_280_303, 20_280_225, 20_280_226),
])
func aWeekIsSevenDaysOfTheCalendar(today: Int, weekAgo: Int, sixDaysAgo: Int) throws {
    let zone = try #require(TimeZone(identifier: "Europe/Berlin"))
    let days = [weekAgo, sixDaysAgo, today].map {
        HealthDay(day: Day(number: $0), health: Health(), crashReports: 1)
    }
    // Just after midnight: the day is that of this part of the world.
    let made = trend(
        .crashes, days, at: Day(number: today).start(in: zone) + 60,
        clock: ClockStyle(has24Hours: true, timeZone: zone))
    #expect(made?.marks == .reports([1, 2]))
}

@Test func theMonthOfTheLeftEndIsThatOfAYearAgo() {
    let days = [HealthDay(day: Day(number: 20_271_201), health: Health(), crashReports: 0)]
    #expect(trend(.crashes, days, at: noon(20_280_229))?.age == .months(left: "Feb 2027"))
}

@Test(arguments: [
    (HealthValue.battery, "line at 80%"), (.drive, "self-test, weekly"),
    (.heat, "hours above normal"), (.memory, "hours above normal"), (.crashes, "per week"),
])
func theMeaningOfTheMarksIsSaid(value: HealthValue, meaning: String) {
    #expect(trend(value, year)?.meaning == meaning)
}

@Test func voiceOverHearsOneSentenceOfAYear() {
    let days = [day(364 - 7, Health(battery: battery(88))), day(0, Health(battery: battery(80)))]
    #expect(trend(.battery, days)?.label == "Battery, last 12 months: from 88% to 80%.")
    #expect(
        trend(.drive, year)?.label == "SSD, last 12 months: self-test verified in 52 of 52 weeks.")
    #expect(trend(.heat, year)?.label == "Heat, last 12 months: 6 hours above normal.")
    #expect(trend(.memory, year)?.label == "Memory, last 12 months: 12 hours above normal.")
    #expect(trend(.crashes, year)?.label == "Crashes, last 12 months: 364 reports.")
}

@Test func voiceOverHearsOneSentenceOfTheFirstWeeks() {
    let days = (0...30).reversed().map { day($0, reports: $0 < 8 ? 1 : 0) }
    #expect(trend(.crashes, days)?.label == "Crashes, since 26 Nov: 8 reports.")
    #expect(trend(.crashes, [day(30, reports: 0)])?.label == "Crashes, since 26 Nov: no reports.")
    #expect(trend(.crashes, [day(0, reports: 1)])?.label == "Crashes, today: 1 report.")
}

@Test func voiceOverHearsOneSentenceOfTheFirstDay() {
    let health = Health(
        battery: battery(80), drive: drive("Verified"), heat: heat(0), memory: memory(600))
    let days = [day(0, health)]
    #expect(trend(.battery, days)?.label == "Battery, today: 80%.")
    #expect(trend(.drive, days)?.label == "SSD, today: self-test verified.")
    #expect(trend(.heat, days)?.label == "Heat, today: no hours above normal.")
    #expect(trend(.memory, days)?.label == "Memory, today: less than 1 hour above normal.")
    let failed = [day(0, Health(drive: drive("Failing"), heat: heat(3_600)))]
    #expect(trend(.drive, failed)?.label == "SSD, today: self-test not verified.")
    #expect(trend(.heat, failed)?.label == "Heat, today: 1 hour above normal.")
}

/// A year is named only when the first reading stands in the oldest week of the scale.
@Test(
    arguments: [
        (55, "since 1 Nov"), (359 - 7, "since 8 Jan"), (356, "since 4 Jan"),
        (357, "last 12 months"),
    ])
func voiceOverHearsSinceWhenUntilTheScaleIsFull(ago: Int, span: String) {
    let days = [day(ago, Health(battery: battery(80))), day(0, Health(battery: battery(80)))]
    #expect(trend(.battery, days)?.label == "Battery, \(span): from 80% to 80%.")
}

/// Seen from January, the first day lies in the year before.
@Test(arguments: [(30, "since 11 Dec 2026"), (100, "since 2 Oct 2026"), (9, "since 1 Jan")])
func theFirstDayIsSaidWithItsYearWhenThatIsAnother(ago: Int, span: String) {
    let moment = noon(20_270_110)
    let first = Day(number: 20_270_110).adding(days: -ago)
    let days = [HealthDay(day: first, health: Health(), crashReports: 1)]
    #expect(trend(.crashes, days, at: moment)?.label == "Crashes, \(span): 1 report.")
}
