import Foundation

/// What was read last.
public struct Now: Equatable, Sendable {
    /// When the load was read.
    public let date: Date
    public let load: Load
    public let isOnMains: Bool
    /// What used the CPU between the last two readings of the processes, the heaviest first.
    public let processes: [ProcessUse]
}

/// One row of the record: a minute on mains, five on battery.
public struct Minute: Equatable, Sendable {
    public let start: Date
    public let end: Date
    /// The highest load that was read in it.
    public let load: Double
    public let cores: Int

    public var level: LoadLevel { LoadLevel(load, cores: cores) }

    public init(start: Date, end: Date, load: Double, cores: Int) {
        self.start = start
        self.end = end
        self.load = load
        self.cores = cores
    }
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
