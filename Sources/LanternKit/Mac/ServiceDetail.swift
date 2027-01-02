/// What launchd says of one service when it is asked for that one alone. What it does not say is nothing.
public struct ServiceDetail: Equatable, Sendable {
    /// The file that defines the service.
    package let definition: String?
    /// In launchd's own words, such as `running` or `not running`.
    package let state: String?
    package let program: String?
    /// How often it was started since launchd knows it: since the login, or since the Mac started.
    package let runs: Int?
    package let lastExit: LastExit?

    public init(
        definition: String?, state: String?, program: String?, runs: Int?, lastExit: LastExit?
    ) {
        self.definition = definition
        self.state = state
        self.program = program
        self.runs = runs
        self.lastExit = lastExit
    }
}

/// One service in detail. Who needs it takes this interface, never the real form.
///
/// A reading blocks its thread until the Mac answers.
public protocol ServiceDetailReader: Sendable {
    func read(_ label: String, in domain: ServiceDomain) -> Reading<ServiceDetail>
}

/// One service, through `launchctl print`: no interface for code gives the run count or the definition file.
public struct LaunchctlServiceReader: ServiceDetailReader {
    private let tools: any ToolRunner

    public init(tools: any ToolRunner) {
        self.tools = tools
    }

    public func read(_ label: String, in domain: ServiceDomain) -> Reading<ServiceDetail> {
        let output = tools.run(.launchctlPrint(domain, label: label)).output
        return Reading(
            output.flatMap(ServiceDetail.init(print:)),
            how: "\(SystemTool.Program.launchctl.rawValue) print")
    }
}

extension ServiceDetail {
    /// What launchd writes before the first block of a print. The arguments, the environment and the names in the
    /// blocks are the service's own, and could close a block and write such a line after it: it does not count there.
    /// And the path of the definition, which stands among them, is the service's to choose too.
    private static let beforeTheBlocks: Set<Substring> = ["path", "state", "program"]
    /// What a count of runs can be: a service that started each second for thirty years.
    private static let counts = 0...1_000_000_000

    /// Reads the service's own lines, `name = value`, and the first of its arguments.
    fileprivate init?(print: String) {
        let lines = print.split(separator: "\n")
        guard lines.count > 1 else { return nil }
        // Its own lines stand one step in. What stands deeper belongs to a block of the print.
        let margin = lines[1].prefix(while: \.isWhitespace)

        var fields: [Substring: Substring] = [:]
        // launchd writes each line once. One that stands twice, one of the two was written by the service.
        var twice: Set<Substring> = []
        var firstArgument: Substring?
        var block: Substring?
        var isPastABlock = false
        for line in lines.dropFirst() {
            if let name = block {
                if line == margin + "}" {
                    block = nil
                } else if name == "arguments", firstArgument == nil {
                    firstArgument = line.drop(while: \.isWhitespace)
                }
            } else if let equals = line.firstRange(of: " = ") {
                let name = line[..<equals.lowerBound].dropFirst(margin.count)
                let value = line[equals.upperBound...]
                if value == "{" {
                    block = name
                    isPastABlock = true
                } else if !isPastABlock || !Self.beforeTheBlocks.contains(name) {
                    if fields.updateValue(value, forKey: name) != nil { twice.insert(name) }
                }
            }
        }
        // Which of two lines before the blocks is launchd's cannot be told: the print then proves nothing, and so
        // not that the service is Apple's.
        guard twice.isDisjoint(with: Self.beforeTheBlocks) else {
            self.init(definition: nil, state: nil, program: nil, runs: nil, lastExit: nil)
            return
        }
        // What launchd writes in place of a service names no state.
        guard let state = fields["state"] else { return nil }
        self.init(
            // Of a job that a program has submitted it is no path: `(submitted by smd.392)`.
            definition: fields["path"].flatMap { $0.hasPrefix("/") ? String($0) : nil },
            state: String(state),
            program: (fields["program"] ?? firstArgument).map(String.init),
            runs: twice.contains("runs")
                ? nil
                : fields["runs"].flatMap { Int($0) }.flatMap {
                    Self.counts.contains($0) ? $0 : nil
                },
            lastExit: twice.isDisjoint(with: ["last exit code", "last terminating signal"])
                ? LastExit(
                    code: fields["last exit code"], signal: fields["last terminating signal"])
                : nil)
    }
}

extension LastExit {
    /// Reads `1`, `78: EX_CONFIG` or `(never exited)`, and `Killed: 9` when a signal ended the run.
    fileprivate init?(code: Substring?, signal: Substring?) {
        if let number = signal?.split(separator: " ").last.flatMap({ Int32($0) }) {
            self = .signal(number)
        } else if let number = code?.prefix(while: { $0 != ":" }), let exit = Int32(number) {
            self = .code(exit)
        } else if code == "(never exited)" {
            self = .never
        } else {
            return nil
        }
    }
}
