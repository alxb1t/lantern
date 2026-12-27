import Foundation
import Testing

@testable import LanternKit

/// The system's own tools, with a minute in place of two seconds: a slow Mac is no failure here.
private let patientTools = SystemToolRunner(toolsUnder: "", limit: .seconds(60))

/// Readings of the Mac that the tests run on, whatever Mac it is.
struct LiveReadings {
    @Test func load() throws {
        let load = try #require(SystemLoadReader().read().value)

        #expect(load.oneMinute >= 0 && load.fiveMinutes >= 0 && load.fifteenMinutes >= 0)
        #expect(load.cores >= 1)
    }

    @Test func processes() throws {
        let processes = try #require(PsProcessReader(tools: patientTools).read().value)

        let own = try #require(processes.first { $0.id == getpid() })
        #expect(own.parent == getppid())
        #expect(own.user == getuid())
        #expect(own.residentBytes > 0)
        #expect(processes.first { $0.id == 1 }?.user == 0)
        #expect(processes.contains { $0.cpuTime > .zero })
    }

    @Test(arguments: [
        SystemTool.ps, .launchctlPrint(.system), .systemProfiler(.battery), .systemProfiler(.drive),
    ])
    func tools(tool: SystemTool) {
        #expect(patientTools.run(tool).output?.isEmpty == false)
    }

    /// The whole of `make readings`. On GitHub it is printed too: the log of a run shows what that Mac gives.
    @Test func report() {
        let report = Mac.real.report()
        let lines = report.split(separator: "\n")

        for name in ["load", "processes"] {
            #expect(
                lines.contains { $0.hasPrefix("\(name) ") && $0.hasSuffix(" ms") },
                "No line for \(name)")
        }
        if ProcessInfo.processInfo.environment["CI"] != nil { print(report) }
    }
}
