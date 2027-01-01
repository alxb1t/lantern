/// How something stands, by the fixed rules of the design (`docs/design/SPEC.md`, section 2) and the limits in
/// `Limits`. What is not available has none.
public enum Status: Int, Comparable, CaseIterable, Sendable {
    case ok
    case watch
    case warn

    public static func < (one: Status, other: Status) -> Bool { one.rawValue < other.rawValue }
}

extension LoadLevel {
    public var status: Status { isOverloaded ? .watch : .ok }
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
