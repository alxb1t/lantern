/// Every limit that Lantern goes by, each with one name: those of the design (`docs/design/SPEC.md`, sections 2, 5.1
/// and 8) and those of the plans. A limit is changed here and nowhere else.
public enum Limits {
    // The load, in parts of the cores.

    /// From here on the load is busy.
    public static let busyLoad = 0.6
    /// Above this it is overloaded: work waits for a core.
    public static let overloadedLoad = 1.0

    /// A peak is over when the load was not seen above the cores for so long.
    static let peakIsOver = Duration.seconds(300)
    /// A shorter peak is not marked.
    static let shortestPeak = Duration.seconds(120)

    // How often the Mac is read, and a row is written.

    /// A row of the record, with a reading of the load and the processes at its end.
    static let minuteOnMains = Duration.seconds(60)
    static let minuteOnBattery = Duration.seconds(300)
    /// The load and the processes, with the popover or the window open, on mains.
    static let screenOpen = Duration.seconds(5)
    /// The same while the load is busy (plan 01, D1).
    static let busy = Duration.seconds(10)
    /// How much later than its time a reading may come, as a part of the time between two: macOS then wakes the
    /// processor once for many.
    static let lateness = 0.1

    /// So many rows are missed before what was read last is too old to go on from.
    static let missedReadings = 3
    /// A reading that has not come by then is a missed one. A system tool has 2 seconds of these.
    static let patience = Duration.seconds(3)

    // The record.

    /// The processes of a row: those with the most CPU time.
    static let processesOfAMinute = 15
}
