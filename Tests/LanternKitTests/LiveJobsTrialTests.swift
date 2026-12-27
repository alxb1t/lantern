import Foundation
import Testing

@testable import LanternKit

private func launchctlPrint(_ target: String) -> (status: Int32, text: String) {
    let tool = Process()
    tool.executableURL = URL(filePath: "/bin/launchctl")
    tool.arguments = ["print", target]
    let pipe = Pipe()
    tool.standardOutput = pipe
    tool.standardError = pipe
    try? tool.run()
    let text = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    tool.waitUntilExit()
    return (tool.terminationStatus, text)
}

/// In which of launchd's domains each service of GitHub's Mac is printed, for the log of one run.
@Test(.enabled(if: ProcessInfo.processInfo.environment["CI"] != nil)) func liveJobsTrial() {
    let user = getuid()
    var domains: [String: Int] = [:]
    var ends: [String: Int] = [:]
    var shown = 0
    for job in LaunchdJobs().jobs(of: .user(user)) ?? [] {
        let label = job["Label"] as? String ?? ""
        let gui = launchctlPrint("gui/\(user)/\(label)")
        let own = launchctlPrint("user/\(user)/\(label)")
        let types =
            (job["LimitLoadToSessionType"] as? [String]) ?? [
                "\(job["LimitLoadToSessionType"] ?? "none")"
            ]
        let key = "session \(types), gui \(gui.status), user \(own.status)"
        domains[key, default: 0] += 1
        if gui.status != 0, shown < 4 {
            shown += 1
            print("TRIAL \(label): gui says \(gui.text)TRIAL user says \(own.text.prefix(1_200))")
        }
        for line in (gui.text + own.text).split(separator: "\n") where line.hasPrefix("\tlast ") {
            ends["\(line), job \(job["LastExitStatus"] ?? "none")", default: 0] += 1
        }
    }
    for domain in domains { print("TRIAL \(domain)") }
    for end in ends { print("TRIAL \(end)") }
    print("TRIAL gui " + launchctlPrint("gui/\(user)").text.prefix(600))
    print("TRIAL user " + launchctlPrint("user/\(user)").text.prefix(600))
}
