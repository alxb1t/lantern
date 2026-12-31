import Foundation

/// What is gathered for the next row of the record.
struct Stretch {
    let start: Moment
    /// When the load was last read.
    private(set) var lastReading: Moment
    /// The highest load.
    private var load: Load?
    /// When the load was first read above the limit of the overload, and when it was first read below it
    /// again.
    private var overload: (start: Duration, end: Duration?)?
    var usage = Usage()

    init(start: Moment) {
        self.start = start
        lastReading = start
    }

    /// The stretch that comes right after another. A load that was above the limit at the end of that is so at the
    /// start of this.
    init(start: Moment, after last: Stretch) {
        self.init(start: start)
        if last.load != nil, let overload = last.overload, overload.end == nil {
            self.overload = (start.elapsed, nil)
        }
    }

    mutating func add(_ load: Load, at moment: Moment) {
        lastReading = moment
        if load.oneMinute >= self.load?.oneMinute ?? 0 { self.load = load }
        if load.level.isOverloaded {
            overload = (overload?.start ?? moment.elapsed, nil)
        } else if let last = overload, last.end == nil {
            overload = (last.start, moment.elapsed)
        }
    }

    /// The row of the stretch, when it ends now. Without a load there is none.
    func row(endingAt end: Moment) -> Minute? {
        guard let load, end.elapsed > start.elapsed else { return nil }
        // By the clock of its end: somebody may have set the clock since its start.
        func date(_ elapsed: Duration) -> Date {
            (end.date - (end.elapsed - elapsed) / .seconds(1)).wholeSecond
        }
        return Minute(
            start: date(start.elapsed), end: date(end.elapsed), load: load.oneMinute,
            cores: load.cores,
            overload: overload.map {
                DateInterval(start: date($0.start), end: date($0.end ?? end.elapsed))
            })
    }
}
