/// One process of the Mac, whoever's it is.
public struct RunningProcess: Equatable, Sendable {
    package let id: Int32
    public let parent: Int32
    /// The id of the user it runs as: 0 is root.
    package let user: UInt32
    public let residentBytes: Int
    /// The CPU time it has used since it started.
    package let cpuTime: Duration
    /// Its program. A few give a bare name in place of a path.
    package let path: String

    /// The last part of the path, cleaned as a name from outside is.
    package var name: String {
        let name = (path.split(separator: "/").last.map(String.init) ?? path).cleanedName
        return name.isEmpty ? "unnamed" : name
    }

    public init(
        id: Int32, parent: Int32, user: UInt32, residentBytes: Int, cpuTime: Duration, path: String
    ) {
        self.id = id
        self.parent = parent
        self.user = user
        self.residentBytes = residentBytes
        self.cpuTime = cpuTime
        self.path = path
    }
}

/// Every process, through `ps`: code alone is refused those of root and of other users.
public struct PsProcessReader: Reader {
    private let tools: any ToolRunner

    public init(tools: any ToolRunner) {
        self.tools = tools
    }

    public func read() -> Reading<[RunningProcess]> {
        let lines = tools.run(.ps).output?.split(separator: "\n") ?? []
        let processes = lines.compactMap(RunningProcess.init(lineOfPs:))
        // A Mac without a process does not exist: an empty list is no answer.
        return Reading(
            processes.isEmpty ? nil : processes, how: SystemTool.ps.program.rawValue)
    }
}

extension RunningProcess {
    /// Reads one line in the columns that `SystemTool.ps` asks for. The path is the last, for its spaces.
    fileprivate init?(lineOfPs line: Substring) {
        let columns = line.split(separator: " ", maxSplits: 5)
        guard columns.count == 6, let id = Int32(columns[0]), let parent = Int32(columns[1]),
            let user = UInt32(columns[2]), let residentKB = Int(columns[3]),
            let cpuTime = Duration(clock: columns[4])
        else { return nil }
        let (residentBytes, isTooMuch) = residentKB.multipliedReportingOverflow(by: 1024)
        guard !isTooMuch else { return nil }
        self.init(
            id: id, parent: parent, user: user, residentBytes: residentBytes, cpuTime: cpuTime,
            path: String(columns[5]))
    }
}

extension Duration {
    /// Reads `minutes:seconds.hundredths`, or the same with hours in front.
    fileprivate init?(clock: Substring) {
        let parts = clock.split(separator: ".")
        guard let whole = parts.first, parts.count <= 2 else { return nil }
        var seconds = 0
        for part in whole.split(separator: ":") {
            guard let number = Int(part) else { return nil }
            seconds = seconds * 60 + number
        }
        guard let hundredths = parts.count == 2 ? Int(parts[1]) : 0 else { return nil }
        self = .seconds(seconds) + .milliseconds(hundredths * 10)
    }
}
