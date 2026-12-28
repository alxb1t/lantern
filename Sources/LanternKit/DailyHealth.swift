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
    /// The same for the memory pressure.
    private var lastPressure: Duration?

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

    /// Takes the free space as it is now, for what is shown: the record gets it with the health.
    mutating func see(_ disk: Disk?, at moment: Moment) {
        take(disk, in: \.disk, at: moment)
    }

    /// Keeps an answer. The health is read again after at most this interval.
    mutating func keep(_ answer: HealthAnswer, at moment: Moment, interval: Duration) throws {
        switch answer {
        case .battery(let new): try keep(new, in: \.battery, as: .battery, at: moment)
        case .drive(let new): try keep(new, in: \.drive, as: .drive, at: moment)
        case .heat(let state, let degrees):
            let heat = state.map {
                Heat(
                    state: $0, degrees: degrees,
                    secondsAboveNominal: secondsAboveNominal(
                        with: $0, at: moment, interval: interval))
            }
            try keep(heat, in: \.heat, as: .heat, at: moment)
        case .memory(let new):
            let use = new.map {
                MemoryUse(
                    pressure: $0.pressure, memory: $0.memory,
                    secondsAboveNormal: secondsAboveNormal(
                        with: $0.pressure, at: moment, interval: interval))
            }
            try keep(use, in: \.memory, as: .memory, at: moment)
        case .crashes(let new):
            let count = new.map(CrashCount.init)
            try keep(count, in: \.crashes, as: .crashes, at: moment)
            if let new { try keepReports(of: new, at: moment) }
        case .disk(let new): try keep(new, in: \.disk, as: .disk, at: moment)
        }
    }

    private mutating func keep<Value: Codable>(
        _ new: Value?, in place: WritableKeyPath<Health, Dated<Value>?>, as value: HealthValue,
        at moment: Moment
    ) throws {
        if let dated = take(new, in: place, at: moment) {
            try record.keep(dated, as: value, on: day(of: moment))
        }
    }

    /// Puts what was read in its place, and gives it. Nothing leaves what was read earlier the same day.
    @discardableResult
    private mutating func take<Value>(
        _ new: Value?, in place: WritableKeyPath<Health, Dated<Value>?>, at moment: Moment
    ) -> Dated<Value>? {
        guard let new else {
            if let last = latest[keyPath: place],
                Day(last.date, in: timeZone) != day(of: moment)
            {
                latest[keyPath: place] = nil
            }
            return nil
        }
        // Never rounded up: that could make it one of the next day.
        let second = moment.date.timeIntervalSince1970.rounded(.down)
        let dated = Dated(new, date: Date(timeIntervalSince1970: second))
        latest[keyPath: place] = dated
        return dated
    }

    /// Those of the day until now, above nominal.
    private mutating func secondsAboveNominal(
        with state: HeatState, at moment: Moment, interval: Duration
    ) -> Double {
        let time = Self.time(since: &lastHeat, at: moment, interval: interval)
        let before = total(of: moment, in: \.heat) { $0.secondsAboveNominal }
        return (before ?? 0) + (state > .nominal ? time : 0)
    }

    /// The same above normal. Without a pressure nothing is counted, and what was counted earlier that day stays.
    private mutating func secondsAboveNormal(
        with pressure: MemoryPressure?, at moment: Moment, interval: Duration
    ) -> Double? {
        let before = total(of: moment, in: \.memory) { $0.secondsAboveNormal }
        guard let pressure else { return before }
        let time = Self.time(since: &lastPressure, at: moment, interval: interval)
        return (before ?? 0) + (pressure != .normal ? time : 0)
    }

    /// The seconds that a reading stands for: those since the one before, as long as the Mac was awake, and for no more
    /// than one interval. The first stands for none.
    private static func time(
        since last: inout Duration?, at moment: Moment, interval: Duration
    ) -> Double {
        let time = min(last.map { moment.awake - $0 } ?? .zero, interval)
        last = moment.awake
        return time / .seconds(1)
    }

    /// The total of a day so far: that of what was read last, when that was on this day. So it goes on also when the
    /// record does not take it. Else it is what the record has of the day, as after the clock was set back; a record
    /// that cannot be read holds up no reading.
    private func total<Value: Equatable & Sendable>(
        of moment: Moment, in place: KeyPath<Health, Dated<Value>?>, _ total: (Value) -> Double?
    ) -> Double? {
        let today = day(of: moment)
        if let last = latest[keyPath: place], Day(last.date, in: timeZone) == today {
            return total(last.value)
        }
        let kept = try? record.health(from: today, to: today).first?.health
        return kept?[keyPath: place].flatMap { total($0.value) }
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
