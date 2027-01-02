import Foundation

/// The questions of a screen that the record answers. What was read last is in `Engine` itself.
extension Engine {
    /// The rows of the last hour, day or week, the oldest first.
    package func minutes(over span: Span) throws -> [Minute] {
        try record.minutes(in: interval(of: span))
    }

    /// The rows that lie in this stretch, or partly in it, the oldest first.
    package func minutes(in stretch: DateInterval) throws -> [Minute] {
        try record.minutes(in: stretch)
    }

    /// When the record begins: `History starts today at 13:44`. Nothing before the first row.
    public func historyBegan() throws -> Date? {
        try record.firstMinute()?.start
    }

    /// Why this stretch has no row. Nothing when it has one.
    public func silence(in stretch: DateInterval) throws -> Silence? {
        guard try record.minutes(in: stretch).isEmpty else { return nil }
        return try record.asleep(in: stretch).isEmpty ? .noRecord : .asleep
    }

    /// The peaks of the last hour, day or week, the oldest first.
    package func peaks(over span: Span) throws -> [Peak] {
        try peaks(in: interval(of: span))
    }

    /// The peaks that lie in this stretch, or partly in it, the oldest first. Each is whole, also when it began
    /// before. They are found in the rows, so the newest is as long as these say.
    package func peaks(in stretch: DateInterval) throws -> [Peak] {
        let now = time.now.date
        return Peak.peaks(
            in: try record.overloadedMinutes(from: stretch.start, until: now), seenAt: now
        )
        .filter { $0.stretch.start < stretch.end && $0.stretch.end > stretch.start }
    }

    /// What used the CPU in this stretch, a moment's or a peak's: each process at its highest, the heaviest first.
    package func processes(in stretch: DateInterval) throws -> [ProcessUse] {
        try record.highest(in: stretch)
    }

    /// The CPU time that each process used over the last hour, day or week, the most first. It is added up from the
    /// rows, which hold the heaviest of each minute: a small, steady process reads low.
    package func cpuTime(over span: Span) throws -> [ProcessUse] {
        try record.total(in: interval(of: span))
    }

    private func interval(of span: Span) -> DateInterval {
        let now = time.now.date
        return DateInterval(start: now - span.seconds, end: now)
    }
}
