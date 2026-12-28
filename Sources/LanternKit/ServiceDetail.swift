/// What launchd says of one service when it is asked for that one alone. What it does not say is nothing.
public struct ServiceDetail: Equatable, Sendable {
    /// The file that defines the service.
    public let definition: String?
    /// In launchd's own words, such as `running` or `not running`.
    public let state: String?
    public let program: String?
    /// How often it was started since launchd knows it: since the login, or since the Mac started.
    public let runs: Int?
    public let lastExit: LastExit?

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
    /// Reads the service's own lines, `name = value`, and the first of its arguments.
    fileprivate init?(print: String) {
        let lines = print.split(separator: "\n")
        guard lines.count > 1 else { return nil }
        // Its own lines stand one step in. What stands deeper belongs to a block of the print.
        let margin = lines[1].prefix(while: \.isWhitespace)

        var fields: [Substring: Substring] = [:]
        var firstArgument: Substring?
        var block: Substring?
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
                if value == "{" { block = name } else { fields[name] = value }
            }
        }
        // What launchd writes in place of a service names no state.
        guard let state = fields["state"] else { return nil }
        self.init(
            // Of a job that a program has submitted it is no path: `(submitted by smd.392)`.
            definition: fields["path"].flatMap { $0.hasPrefix("/") ? String($0) : nil },
            state: String(state),
            program: (fields["program"] ?? firstArgument).map(String.init),
            runs: fields["runs"].flatMap { Int($0) },
            lastExit: LastExit(
                code: fields["last exit code"], signal: fields["last terminating signal"]))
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
