import Foundation

/// What the engine keeps of the load between two readings, and what it gathers for the next row of the record.
struct LoadState {
    private(set) var lastLoad: (date: Date, load: Load)?
    /// Since when the load has its level. Nothing after a time that nobody saw.
    private(set) var levelRun: LevelRun?
    /// Until when that is good enough to show, by `Moment.awake`. Nothing when it is not any more.
    var dataEnds: Duration?
    /// What used the CPU between the last two readings of the processes.
    private(set) var heaviest: [ProcessUse] = []
    /// What is gathered for the next row.
    private(set) var stretch: Stretch
    private var meter = CPUMeter()
    /// The last sleep, as long as no row came after it.
    private var lastSleep: DateInterval?
    /// Whether the last row of the minute could not be written.
    var isMinuteLost = false

    /// With the level at the end of the record, for an engine whose first stretch begins at this moment.
    init(levelRun: LevelRun?, at start: Moment) {
        self.levelRun = levelRun
        stretch = Stretch(start: start)
    }

    mutating func take(_ load: Load, at moment: Moment, goodUntil end: Duration) {
        dataEnds = end
        stretch.add(load, at: moment)
        lastLoad = (moment.date, load)
        if levelRun?.level != load.level {
            levelRun = LevelRun(level: load.level, start: moment.elapsed)
        }
    }

    /// Says no when nothing can be said of the CPU yet: at the first reading, and at the first after a gap.
    mutating func take(_ processes: [RunningProcess], at moment: Moment) -> Bool {
        guard let usage = meter.usage(of: processes, at: moment.elapsed) else { return false }
        stretch.usage.append(usage)
        heaviest = usage.heaviest
        return true
    }

    /// There is no data any more.
    mutating func dropData() {
        dataEnds = nil
        levelRun = nil
    }

    /// Nobody was there for a while: all that hangs on what was read before begins anew.
    mutating func beginAnew(at moment: Moment) {
        stretch = Stretch(start: moment)
        levelRun = nil
        meter = CPUMeter()
        heaviest = []
    }

    /// Ends the stretch for its row, and begins the next.
    mutating func closeStretch(at moment: Moment) -> Stretch {
        let closed = stretch
        stretch = Stretch(start: moment, after: closed)
        return closed
    }

    /// Takes a sleep, and gives it as it is to be kept: as one with the last, when the Mac was awake only briefly
    /// between the two.
    mutating func take(sleep: DateInterval) -> DateInterval {
        var asleep = sleep
        if let last = lastSleep,
            case let awake = asleep.start.timeIntervalSince(last.end),
            awake >= 0, awake < Limits.shortWake / .seconds(1)
        {
            asleep = DateInterval(start: last.start, end: asleep.end)
        }
        lastSleep = asleep
        return asleep
    }

    /// A row comes now: a sleep after it is a sleep of its own.
    mutating func beginRow() {
        lastSleep = nil
        isMinuteLost = true
    }
}
