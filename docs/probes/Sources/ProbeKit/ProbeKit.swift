import Darwin
import Foundation

// The one runner: a system tool by its full path, with fixed arguments, without a shell, and with a time limit.
public struct ToolResult {
    public let status: Int32
    public let out: String
    public let seconds: Double
    public let timedOut: Bool
}

public func runTool(_ path: String, _ arguments: [String], limit: TimeInterval = 2) -> ToolResult {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: path)
    process.arguments = arguments
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    process.standardInput = FileHandle.nullDevice
    let start = Date()
    do { try process.run() } catch {
        return ToolResult(status: -1, out: "", seconds: 0, timedOut: false)
    }
    let late = DispatchWorkItem { process.terminate() }
    DispatchQueue.global().asyncAfter(deadline: .now() + limit, execute: late)
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    let seconds = Date().timeIntervalSince(start)
    late.cancel()
    return ToolResult(
        status: process.terminationStatus, out: String(decoding: data, as: UTF8.self),
        seconds: seconds, timedOut: seconds >= limit)
}

// One process, as `ps` gives it. `cpu` is the CPU time it has used so far, in seconds.
public struct Proc {
    public let pid: Int32
    public let parent: Int32
    public let user: UInt32
    public let residentKB: Int
    public let cpu: Double
    public let path: String
    public var name: String { String(path.split(separator: "/").last ?? Substring(path)) }
}

public func readProcesses() -> (list: [Proc], seconds: Double) {
    let result = runTool("/bin/ps", ["-axo", "pid=,ppid=,uid=,rss=,time=,comm="])
    var list: [Proc] = []
    for line in result.out.split(separator: "\n") {
        let parts = line.split(separator: " ", maxSplits: 5, omittingEmptySubsequences: true)
        guard parts.count == 6, let pid = Int32(parts[0]), let parent = Int32(parts[1]),
            let user = UInt32(parts[2]), let rss = Int(parts[3])
        else { continue }
        // `time` reads 12:34.56, minutes first; with hours, 1:02:03.45.
        var cpu = 0.0
        for piece in parts[4].split(separator: ":") { cpu = cpu * 60 + (Double(piece) ?? 0) }
        list.append(
            Proc(
                pid: pid, parent: parent, user: user, residentKB: rss, cpu: cpu,
                path: String(parts[5])))
    }
    return (list, result.seconds)
}

// The app a process belongs to, by plan 03, D2.
public func app(of proc: Proc, among all: [Int32: Proc]) -> String? {
    func bundle(_ path: String) -> String? {
        guard let end = path.range(of: ".app/") else { return nil }
        return String(path[..<end.lowerBound].split(separator: "/").last ?? "")
    }
    var current: Proc? = proc
    var steps = 0
    while let one = current, steps < 32 {
        if let name = bundle(one.path) { return name }
        current = one.parent > 1 ? all[one.parent] : nil
        steps += 1
    }
    let apple = ["/System/", "/usr/libexec/", "/usr/sbin/", "/usr/bin/", "/sbin/", "/bin/", "/Library/Apple/"]
    return apple.contains(where: proc.path.hasPrefix) ? "macOS" : nil
}

// What this process has cost so far: its own CPU time and that of the tools it has run and waited for.
public func cpuSeconds() -> (own: Double, tools: Double) {
    func seconds(_ who: Int32) -> Double {
        var usage = rusage()
        getrusage(who, &usage)
        let user = Double(usage.ru_utime.tv_sec) + Double(usage.ru_utime.tv_usec) / 1e6
        let system = Double(usage.ru_stime.tv_sec) + Double(usage.ru_stime.tv_usec) / 1e6
        return user + system
    }
    return (seconds(RUSAGE_SELF), seconds(RUSAGE_CHILDREN))
}

// The memory figure Activity Monitor shows for this process, in MB.
public func footprintMB() -> Double {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
    let result = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
            task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
        }
    }
    return result == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : -1
}
