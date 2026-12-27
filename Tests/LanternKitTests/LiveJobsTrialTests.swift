import Foundation
import Testing

@testable import LanternKit

/// What launchd's dictionaries hold on GitHub's Mac, for the log of one run.
@Test(.enabled(if: ProcessInfo.processInfo.environment["CI"] != nil)) func liveJobsTrial() {
    let tools = SystemToolRunner(toolsUnder: "", limit: .seconds(60))
    let reader = LaunchctlServiceReader(tools: tools)
    for domain in [ServiceDomain.system, .user(getuid())] {
        let jobs = LaunchdJobs().jobs(of: domain) ?? []
        let services = JobServiceReader(domain: domain, source: LaunchdJobs()).read().value ?? []
        var keys: [String: Int] = [:]
        var statuses: [String: Int] = [:]
        for job in jobs {
            for key in job.keys { keys[key, default: 0] += 1 }
            statuses["\(job["LastExitStatus"] ?? "none")", default: 0] += 1
        }
        print("TRIAL \(domain): \(jobs.count) jobs, \(services.count) services")
        print("TRIAL keys \(keys.sorted { $0.value > $1.value })")
        print("TRIAL statuses \(statuses)")
        var pairs: [String: Int] = [:]
        for service in services.prefix(60) {
            let detail = reader.read(service.label, in: domain).value
            let print = detail?.lastExit.map { "\($0)" } ?? "nothing"
            let runs = (detail?.runs ?? -1) > 0 ? "has run" : "has not run"
            let now = service.processID == nil ? "idle" : "running"
            pairs["\(now), \(runs): job \(service.lastExit), print \(print)", default: 0] += 1
        }
        for pair in pairs { print("TRIAL \(pair)") }
        let ended = services.filter { $0.lastExit != .never && $0.lastExit != .code(0) }.prefix(3)
        for service in services.prefix(1) + ended {
            print("TRIAL PRINT")
            print(tools.run(.launchctlPrint(domain, label: service.label)).output ?? "nothing")
        }
    }
    let reports = CrashReportReader().read()
    print("TRIAL crashes \(String(describing: reports.value))")
}
