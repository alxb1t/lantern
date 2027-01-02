import Foundation

extension Engine {
    /// What has changed. Who shows it asks the engine for the new value. The values that some cases carry are for the
    /// line that the `engine` program prints. The app reads one of them too, the reason of `notRecorded`, which it says.
    /// The value of `givesWay` is read by no program: both ask for `cost`, and a test holds the value.
    package enum Change: Equatable, Sendable {
        case load
        /// Three readings of the load were missed. The next `load` ends it.
        case noData
        case processes
        /// The plug went in or out.
        case power
        /// The services were read, and something of them is new. With those that are in another state than at the
        /// reading before. Of those that this engine sees for the first time, only the ones that are failing or
        /// crash-looping are in it: at its first reading that is every service of the Mac. When that gave nothing, it is
        /// told once, with none.
        case services([KnownService])
        /// The health was read: all of it that is due and that answers.
        case health
        /// The free space was read, and what a screen shows of the disk is another than before.
        case disk
        /// A scan of the disk has begun, has read a place or is over; or a place was read once more.
        case scan
        /// A row was added to the record.
        case minute(Minute)
        /// The Mac slept in this stretch. One that begins where an earlier one began takes its place.
        case asleep(DateInterval)
        /// A row could not be written, for this reason, such as a full disk. The next one is tried all the same.
        case notRecorded(String)
        /// The engine costs too much, and its schedule gives way so far; or nothing gives way any more.
        case givesWay(GivingWay?)
    }
}

/// What was read last.
public struct Now: Equatable, Sendable {
    /// When the load was read.
    public let date: Date
    public let load: Load
    /// Since when the load has its level, without a break. A sleep, and a time without readings, is one.
    public let levelSince: Date
    public let isOnMains: Bool
    /// What used the CPU between the last two readings of the processes, the heaviest first. Empty until there are two:
    /// after the start, and after each sleep.
    public let processes: [ProcessUse]

    public init(
        date: Date, load: Load, levelSince: Date, isOnMains: Bool, processes: [ProcessUse] = []
    ) {
        self.date = date
        self.load = load
        self.levelSince = levelSince
        self.isOnMains = isOnMains
        self.processes = processes
    }
}

/// One row of the record: a minute on mains, five on battery.
public struct Minute: Equatable, Sendable {
    package let start: Date
    package let end: Date
    /// The highest load that was read in it.
    package let load: Double
    public let cores: Int
    /// When the load was above the limit of the overload: from the first reading that saw it so to the one that saw it below
    /// that again. A row of five minutes may have a few seconds of it.
    package let overload: DateInterval?

    package var level: LoadLevel { LoadLevel(load, cores: cores) }

    /// Without an `overload`, a load above the limit was so for the whole row.
    public init(
        start: Date, end: Date, load: Double, cores: Int, overload: DateInterval? = nil
    ) {
        self.start = start
        self.end = end
        self.load = load
        self.cores = cores
        let isOverloaded = LoadLevel(load, cores: cores).isOverloaded
        self.overload =
            overload ?? (isOverloaded ? DateInterval(start: start, end: end) : nil)
    }
}

/// Why there is no row for a time.
public enum Silence: Equatable, Sendable {
    case asleep
    /// Lantern did not run, or the Mac was off, or somebody set the clock.
    case noRecord
}

/// What the engine costs the Mac, with the tools it starts.
package struct EngineCost: Equatable, Sendable {
    /// The CPU, as a part of one core, on average over the last day. Before there is a day of it, the rest is taken to
    /// go on as it did without a screen.
    package let overADay: Double
    /// Nothing when all is read as often as it should be.
    package let givesWay: GivingWay?
}

/// A stretch of time that ends now.
public enum Span: Sendable {
    case hour, day, week

    var seconds: Double {
        switch self {
        case .hour: 3_600
        case .day: 86_400
        case .week: 604_800
        }
    }
}

/// What a view shows.
public enum Topic: String, CaseIterable, Codable, Sendable {
    case load, hogs, disk, health
}
