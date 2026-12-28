/// How something stands, by the fixed rules of the design (`docs/design/SPEC.md`, section 2) and the limits in
/// `Limits`. What is not available has none.
public enum Status: Int, Comparable, CaseIterable, Sendable {
    case ok
    case watch
    case warn

    public static func < (one: Status, other: Status) -> Bool { one.rawValue < other.rawValue }
}

extension LoadLevel {
    public var status: Status { self == .overloaded ? .watch : .ok }
}

extension Disk {
    public var status: Status {
        let free = Double(freeBytes) / Double(max(bytes, 1))
        return free < Limits.warnFreeDisk ? .warn : free < Limits.watchFreeDisk ? .watch : .ok
    }
}

extension Battery {
    /// What macOS calls a battery with which all is well: System Information says `Normal`, and the same tool says
    /// `Good` when code asks it.
    private static let normalConditions: Set = ["Normal", "Good"]

    var isNormal: Bool { Self.normalConditions.contains(condition) }

    /// macOS's own condition alone (plan 06, D1): what the battery still holds only falls, and a *watch* for it would
    /// never let go.
    public var status: Status { isNormal ? .ok : .warn }
}

extension Drive {
    /// Whether its own test says so.
    var hasFailed: Bool { selfTest.map { $0 != "Verified" } ?? false }

    /// Without the self-test there is none, but for a wear that is too high.
    public var status: Status? {
        let wear = log?.percentageUsed ?? 0
        if hasFailed { return .warn }
        if wear >= Limits.warnWearPercent { return .warn }
        if wear >= Limits.watchWearPercent { return .watch }
        return selfTest == nil ? nil : .ok
    }
}

extension HeatState {
    public var status: Status {
        switch self {
        case .nominal, .fair: .ok
        case .serious: .watch
        case .critical: .warn
        }
    }
}

extension MemoryPressure {
    /// That of the memory as a whole: the swap has none (plan 01, D2).
    public var status: Status {
        switch self {
        case .normal: .ok
        case .warning: .watch
        case .critical: .warn
        }
    }
}

/// What a background service does. The numbers stand in the record: they never change.
public enum ServiceState: Int, CaseIterable, Sendable {
    case idle = 0
    case running = 1
    /// It does not run, and its last run ended with an error.
    case failing = 2
    /// It starts, fails and starts again, whether it runs at the moment or not.
    case crashLooping = 3

    public init(processID: Int32?, lastExit: LastExit, failedStarts: Int) {
        if failedStarts >= Limits.crashLoop {
            self = .crashLooping
        } else if processID != nil {
            self = .running
        } else {
            self = lastExit.isFailure ? .failing : .idle
        }
    }

    public var status: Status {
        switch self {
        case .idle, .running: .ok
        case .failing: .watch
        case .crashLooping: .warn
        }
    }
}

extension LastExit {
    /// Whether the run ended with an error. Two signals are none: 9, with which macOS ends a service that has nothing
    /// to do, and 15, with which launchd asks one to end.
    public var isFailure: Bool {
        switch self {
        case .never, .code(0), .signal(9), .signal(15): false
        case .code, .signal: true
        }
    }
}
