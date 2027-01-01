/// A question to one of the three system tools that the app may run. This is a closed set: whoever asks
/// chooses a question, never a program or its arguments.
public enum SystemTool: Hashable, Sendable {
    /// Every process, of every user.
    case ps
    /// All the services of a domain, or one of them in detail.
    case launchctlPrint(ServiceDomain, label: String? = nil)
    /// One part of what System Information shows.
    case systemProfiler(ProfilerData)

    /// A part of System Information, by the name that `system_profiler` gives it.
    public enum ProfilerData: String, Sendable {
        case battery = "SPPowerDataType"
        case drive = "SPNVMeDataType"
    }

    /// The three programs, each by its full path.
    public enum Program: String, CaseIterable, Sendable {
        case ps = "/bin/ps"
        case launchctl = "/bin/launchctl"
        case systemProfiler = "/usr/sbin/system_profiler"
    }

    public var program: Program {
        switch self {
        case .ps: .ps
        case .launchctlPrint: .launchctl
        case .systemProfiler: .systemProfiler
        }
    }

    /// How long it may take before it is stopped.
    var limit: Duration {
        switch program {
        case .ps, .launchctl: Limits.tool
        case .systemProfiler: Limits.profiler
        }
    }

    public var arguments: [String] {
        switch self {
        case .ps:
            // Without `ww` a long path is cut at the width of a terminal.
            return ["-axww", "-o", "pid=,ppid=,uid=,rss=,time=,comm="]
        case .launchctlPrint(let domain, let label):
            let target = domain.target
            return ["print", label.map { "\(target)/\($0)" } ?? target]
        case .systemProfiler(let data):
            return [data.rawValue, "-json"]
        }
    }
}

/// What came of running a tool.
public enum ToolOutcome: Equatable, Sendable {
    /// It ended with success, and wrote this.
    case output(String)
    /// It ended with this exit code, or with the number of the signal that ended it, below zero.
    case failed(Int32)
    /// It was stopped, because it had not ended in time, or wrote more than a tool may.
    case late
    case notStarted

    public var output: String? {
        if case .output(let text) = self { text } else { nil }
    }
}

/// Runs a system tool and gives what it wrote.
public protocol ToolRunner: Sendable {
    func run(_ tool: SystemTool) -> ToolOutcome
}

extension Duration {
    /// How long `poll` may wait when this much of a tool's time is left, in milliseconds: never below 0, which `poll`
    /// takes as no limit at all.
    var timeForPoll: Int32 { Int32(max(0, (self / .milliseconds(1)).rounded(.up))) }
}
