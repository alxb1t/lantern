import Foundation

/// A time in which each reading of the load gave one level, up to now.
struct LevelRun: Equatable {
    let level: LoadLevel
    /// When it was first read, by `Moment.elapsed`. Below zero when an engine before this one read it.
    let start: Duration

    /// The same by the clock on the wall, as it is set at this moment.
    func began(by moment: Moment) -> Date {
        (moment.date - (moment.elapsed - start) / .seconds(1)).wholeSecond
    }
}

extension Record {
    /// The level at the end of the record, and since when, for an engine that starts at this moment. Nothing when that end
    /// is so long ago that it is not known what went on since.
    func levelRun(at moment: Moment) throws -> LevelRun? {
        let recent = Limits.minuteOnMains * Limits.missedReadings / .seconds(1)
        guard let last = try lastMinute(),
            abs(moment.date.timeIntervalSince(last.end)) < recent,
            let (level, date) = levelAtTheEnd(
                of: try minutes(in: DateInterval(start: last.end - 86_400, end: last.end)))
        else { return nil }
        return LevelRun(
            level: level, start: moment.elapsed - .seconds(moment.date.timeIntervalSince(date)))
    }
}

/// The level at the end of these rows, the oldest first, and when it began. A row has the highest load that was read in
/// it, so a busy time with a calm moment inside one row counts as one.
private func levelAtTheEnd(of rows: [Minute]) -> (LoadLevel, Date)? {
    guard let level = rows.last?.levelAtEnd else { return nil }
    var next: Minute?
    for row in rows.reversed() {
        if let next {
            guard
                abs(next.start.timeIntervalSince(row.end)) < Limits.clockIsPutRight / .seconds(1)
            else { break }
            // While the load is calm it is read at the end of each row: there a busy time was first seen.
            guard row.levelAtEnd == level else {
                return (level, level == .overloaded ? next.start : next.end)
            }
        }
        if let overload = row.overload {
            if level != .overloaded { return (level, overload.end) }
            if overload.start > row.start { return (level, overload.start) }
        }
        next = row
    }
    return next.map { (level, $0.start) }
}

extension Minute {
    /// After an overload the load is busy first, before it is calm.
    fileprivate var levelAtEnd: LoadLevel {
        guard let overload else { return level }
        return overload.end < end ? .busy : .overloaded
    }
}
