/// Where launchd keeps a service.
public enum ServiceDomain: Hashable, Sendable {
    case system
    /// The session of the user with this id, from the login on.
    case user(UInt32)
    /// The services of the user with this id that need no session. They are listed with those of `user`,
    /// and `launchctl` finds them in this domain alone.
    case background(UInt32)
}

extension ServiceDomain {
    /// As `launchctl` names it, and the record.
    var target: String {
        switch self {
        case .system: "system"
        case .user(let id): "gui/\(id)"
        case .background(let id): "user/\(id)"
        }
    }

    init?(target: String) {
        let parts = target.split(separator: "/")
        switch (parts.first, parts.last.flatMap { UInt32($0) }) {
        case ("system", nil): self = .system
        case ("gui", let id?): self = .user(id)
        case ("user", let id?): self = .background(id)
        default: return nil
        }
    }
}

/// How the last run of a service ended, by what launchd keeps of it.
public enum LastExit: Equatable, Sendable {
    /// No run of it has ended yet.
    case never
    case code(Int32)
    /// A signal ended it. For 9 that is no failure: macOS so ends a service that has nothing to do.
    case signal(Int32)
}

/// What a background service does. The numbers stand in the record: they never change.
public enum ServiceState: Int, CaseIterable, Sendable {
    case idle = 0
    case running = 1
    /// It does not run, and its last run ended with an error. Never one of Apple's.
    case failing = 2
    /// It starts, fails and starts again, whether it runs at the moment or not.
    case crashLooping = 3

    /// One of Apple's that ended with an error is idle: many do in the usual course, nobody but Apple can mend one,
    /// and their runs are not counted. Its exit is said all the same. A crash loop is one for any service.
    public init(processID: Int32?, lastExit: LastExit, failedStarts: Int, isApples: Bool) {
        if failedStarts >= Limits.crashLoop {
            self = .crashLooping
        } else if processID != nil {
            self = .running
        } else {
            self = lastExit.isFailure && !isApples ? .failing : .idle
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

/// One background service, whether it runs or not.
public struct Service: Equatable, Sendable {
    package let label: String
    package let domain: ServiceDomain
    /// Nothing when it does not run.
    package let processID: Int32?
    /// Exit code 0 also when no run has ended yet: only the service's detail tells the two apart.
    package let lastExit: LastExit
    public let program: String?
    /// The program's arguments, the first of which is its own name.
    public let arguments: [String]
    /// Nothing when launchd does not say.
    public let startsOnDemand: Bool?

    public init(
        label: String, domain: ServiceDomain, processID: Int32?, lastExit: LastExit,
        program: String?, arguments: [String], startsOnDemand: Bool?
    ) {
        self.label = label
        self.domain = domain
        self.processID = processID
        self.lastExit = lastExit
        self.program = program
        self.arguments = arguments
        self.startsOnDemand = startsOnDemand
    }
}

/// The jobs that launchd keeps, as the dictionaries that the system describes them with.
public protocol JobSource: Sendable {
    /// Nothing when the system does not give them.
    func jobs(of domain: ServiceDomain) -> [[String: Any]]?
}

/// Every service of the system, or of one user: those of the session and those in the background.
public struct JobServiceReader: Reader {
    private let domain: ServiceDomain
    private let source: any JobSource

    public init(domain: ServiceDomain, source: any JobSource) {
        self.domain = domain
        self.source = source
    }

    public func read() -> Reading<[Service]> {
        let jobs = source.jobs(of: domain) ?? []
        // A domain without a job does not exist: an empty list is no answer.
        return Reading(
            jobs.isEmpty ? nil : jobs.compactMap { Service(job: $0, domain: domain) },
            how: "SMCopyAllJobDictionaries")
    }
}

extension Service {
    /// Nothing for a job that is no service: launchd lists each running app as `application.…`.
    fileprivate init?(job: [String: Any], domain: ServiceDomain) {
        guard let label = job["Label"] as? String, !label.hasPrefix("application.") else {
            return nil
        }
        let arguments = job["ProgramArguments"] as? [String] ?? []
        var domain = domain
        if case .user(let id) = domain,
            job["LimitLoadToSessionType"] as? [String] == ["Background"]
        {
            domain = .background(id)
        }
        self.init(
            label: label, domain: domain,
            processID: (job["PID"] as? Int).flatMap(Int32.init(exactly:)),
            lastExit: (job["LastExitStatus"] as? Int).map(LastExit.init(waitStatus:)) ?? .never,
            program: job["Program"] as? String ?? arguments.first, arguments: arguments,
            startsOnDemand: job["OnDemand"] as? Bool)
    }
}

extension LastExit {
    /// Reads a status as `wait` gives it: the signal in the lowest seven bits, the exit code in the second
    /// byte. Below zero it is the signal itself, as `launchctl list` writes it.
    fileprivate init(waitStatus status: Int) {
        let signal = Int32(abs(status) & 0x7f)
        self = signal == 0 ? .code(Int32((status >> 8) & 0xff)) : .signal(signal)
    }
}
