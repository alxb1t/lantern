import Foundation

/// What was read last.
public struct Now: Equatable, Sendable {
    /// When the load was read.
    public let date: Date
    public let load: Load
    public let isOnMains: Bool
    /// What used the CPU between the last two readings of the processes, the heaviest first. Empty until there are two:
    /// after the start, and after each sleep.
    public let processes: [ProcessUse]
}

/// One row of the record: a minute on mains, five on battery.
public struct Minute: Equatable, Sendable {
    public let start: Date
    public let end: Date
    /// The highest load that was read in it.
    public let load: Double
    public let cores: Int
    /// When the load was above the cores: from the first reading that saw it so to the one that saw it below them
    /// again. A row of five minutes may have a few seconds of it.
    public let overload: DateInterval?

    public var level: LoadLevel { LoadLevel(load, cores: cores) }

    /// Without an `overload`, a load above the cores was so for the whole row.
    public init(
        start: Date, end: Date, load: Double, cores: Int, overload: DateInterval? = nil
    ) {
        self.start = start
        self.end = end
        self.load = load
        self.cores = cores
        let isOverloaded = LoadLevel(load, cores: cores) == .overloaded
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
public struct EngineCost: Equatable, Sendable {
    /// The CPU, as a part of one core, on average over the last day. Before there is a day of it, the rest is taken to go
    /// on as it did without a screen.
    public let overADay: Double
    /// Nothing when all is read as often as it should be.
    public let givesWay: GivingWay?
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
public enum Topic: CaseIterable, Sendable {
    case load, hogs, disk, health
}
