import Foundation

/// Keeps the health as it was read last, and the record of each day.
///
/// A reading that gives nothing leaves what was read earlier the same day: that says when it was read. What was read on
/// a day before is then not available any more.
struct DailyHealth {
    private(set) var latest: Health
    private let record: Record
    private let timeZone: TimeZone
    /// When the thermal state was last read, by `Moment.awake`.
    private var lastHeat: Duration?

    /// Goes on with what the record has of this day.
    init(record: Record, timeZone: TimeZone, now: Date) throws {
        self.record = record
        self.timeZone = timeZone
        let today = Day(now, in: timeZone)
        latest = try record.health(from: today, to: today).first?.health ?? Health()
    }

    /// Notes that this value is asked for on this day, and says whether it is for the first time: also when nothing
    /// came of that, and when the engine was started again. What cannot be noted is not asked, and may be the next
    /// time.
    func askOnceADay(for value: HealthValue, at moment: Moment) throws -> Bool {
        try record.noteAsked(value, on: day(of: moment), at: moment.date)
    }

    /// Keeps an answer. The health is read again after at most this interval.
    mutating func keep(_ answer: HealthAnswer, at moment: Moment, interval: Duration) throws {
        switch answer {
        case .battery(let new): try keep(new, in: \.battery, as: .battery, at: moment)
        case .drive(let new): try keep(new, in: \.drive, as: .drive, at: moment)
        case .heat(let state, let degrees):
            let heat = try state.map {
                Heat(
                    state: $0, degrees: degrees,
                    secondsAboveNominal: try secondsAboveNominal(
                        with: $0, at: moment, interval: interval))
            }
            try keep(heat, in: \.heat, as: .heat, at: moment)
        case .memory(let new): try keep(new, in: \.memory, as: .memory, at: moment)
        case .crashes(let new):
            let count = new.map { CrashCount(count: $0.reports.count, newest: $0.reports.first) }
            try keep(count, in: \.crashes, as: .crashes, at: moment)
            if let new { try keepReports(of: new, at: moment) }
        case .disk(let new): try keep(new, in: \.disk, as: .disk, at: moment)
        }
    }

    private mutating func keep<Value: Codable>(
        _ new: Value?, in place: WritableKeyPath<Health, Dated<Value>?>, as value: HealthValue,
        at moment: Moment
    ) throws {
        let day = day(of: moment)
        guard let new else {
            if let last = latest[keyPath: place], Day(last.date, in: timeZone) != day {
                latest[keyPath: place] = nil
            }
            return
        }
        let dated = Dated(new, date: moment.date.wholeSecond)
        latest[keyPath: place] = dated
        try record.keep(dated, as: value, on: day)
    }

    /// Those of the day until now. A reading above nominal stands for the time since the one before, as long as the Mac
    /// was awake, and for no more than one interval.
    private mutating func secondsAboveNominal(
        with state: HeatState, at moment: Moment, interval: Duration
    ) throws -> Double {
        let sinceLast = min(lastHeat.map { moment.awake - $0 } ?? .zero, interval)
        lastHeat = moment.awake
        let day = day(of: moment)
        let before = try record.health(from: day, to: day).first?.health.heat?.value
        return (before?.secondsAboveNominal ?? 0)
            + (state > .nominal ? sinceLast / .seconds(1) : 0)
    }

    /// Keeps how many crashes there were on each of the last days.
    private func keepReports(of crashes: Crashes, at moment: Moment) throws {
        let today = day(of: moment)
        let reports = Dictionary(grouping: crashes.reports) { Day($0.date, in: timeZone) }
        try record.keepCrashReports(
            (0...Crashes.days).map { today.adding(days: -$0) }
                .map { ($0, reports[$0]?.count ?? 0) })
    }

    func trend(days: Int, until now: Date) throws -> [HealthDay] {
        let today = Day(now, in: timeZone)
        return try record.health(from: today.adding(days: 1 - days), to: today)
    }

    private func day(of moment: Moment) -> Day { Day(moment.date, in: timeZone) }
}
