import Darwin
import Foundation
import ProbeKit
import SQLite3

// What the schedule of plan 01 costs: it reads as the engine will, writes the record, and measures itself.
// `cost <quiet minutes> <busy minutes>`. Quiet: everything once a minute. Busy: the load and the processes
// every 5 seconds, as with a screen open, and the services once a minute.

setvbuf(stdout, nil, _IOLBF, 0)
let quiet = Double(CommandLine.arguments.dropFirst().first ?? "14") ?? 14
let busy = Double(CommandLine.arguments.dropFirst(2).first ?? "6") ?? 6
let folder = NSTemporaryDirectory() + "lantern-cost-\(getpid())"
try? FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
var db: OpaquePointer?
sqlite3_open(folder + "/record.db", &db)
sqlite3_exec(db, "pragma journal_mode = wal; create table minute(t integer, load real); create table proc(t integer, name text, app text, cpu real, kb integer);", nil, nil, nil)
let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

let me = getuid()

// The old call of ServiceManagement, found at run time so that its deprecation is no warning.
func jobDictionaries() -> Int {
    typealias Call = @convention(c) (CFString) -> Unmanaged<CFArray>?
    guard let handle = dlopen("/System/Library/Frameworks/ServiceManagement.framework/ServiceManagement", RTLD_NOW),
        let symbol = dlsym(handle, "SMCopyAllJobDictionaries")
    else { return -1 }
    let call = unsafeBitCast(symbol, to: Call.self)
    let jobs = call("Aqua" as CFString)?.takeRetainedValue() as? [[String: Any]] ?? []
    return jobs.count
}
var before: [Int32: Double] = [:]
var minuteCPU: [String: (cpu: Double, kb: Int, app: String)] = [:]

func readLoad() -> Double {
    var load = [Double](repeating: 0, count: 3)
    getloadavg(&load, 3)
    return load[0]
}

func readProcessesOnce() {
    let (list, _) = readProcesses()
    let byPid = Dictionary(uniqueKeysWithValues: list.map { ($0.pid, $0) })
    for proc in list {
        let gained = proc.cpu - (before[proc.pid] ?? proc.cpu)
        guard gained > 0 else { continue }
        var entry = minuteCPU[proc.name] ?? (0, 0, app(of: proc, among: byPid) ?? "")
        entry.cpu += gained
        entry.kb += proc.residentKB
        minuteCPU[proc.name] = entry
    }
    before = Dictionary(uniqueKeysWithValues: list.map { ($0.pid, $0.cpu) })
}

var printed = 0

func readServices() {
    printed = 0
    let domain = runTool("/bin/launchctl", ["print", "gui/\(me)"])
    var inside = false
    for line in domain.out.split(separator: "\n") {
        let text = line.trimmingCharacters(in: .whitespaces)
        if text == "services = {" { inside = true; continue }
        if inside && text == "}" { break }
        // A row is `pid status label`, split by spaces and a tab.
        guard inside, let label = text.split(whereSeparator: { $0 == " " || $0 == "\t" }).last,
            !label.hasPrefix("com.apple."), !label.hasPrefix("application.")
        else { continue }
        printed += 1
        _ = runTool("/bin/launchctl", ["print", "gui/\(me)/\(label)"])
    }
}

func writeMinute(_ load: Double) {
    let now = Int(Date().timeIntervalSince1970)
    sqlite3_exec(db, "begin", nil, nil, nil)
    sqlite3_exec(db, "insert into minute values (\(now), \(load))", nil, nil, nil)
    var statement: OpaquePointer?
    sqlite3_prepare_v2(db, "insert into proc values (?, ?, ?, ?, ?)", -1, &statement, nil)
    for (name, entry) in minuteCPU.sorted(by: { $0.value.cpu > $1.value.cpu }).prefix(15) {
        sqlite3_bind_int64(statement, 1, Int64(now))
        sqlite3_bind_text(statement, 2, name, -1, transient)
        sqlite3_bind_text(statement, 3, entry.app, -1, transient)
        sqlite3_bind_double(statement, 4, entry.cpu)
        sqlite3_bind_int64(statement, 5, Int64(entry.kb))
        sqlite3_step(statement)
        sqlite3_reset(statement)
    }
    sqlite3_finalize(statement)
    sqlite3_exec(db, "commit", nil, nil, nil)
    minuteCPU = [:]
}

func phase(_ name: String, minutes: Double, every seconds: Double) {
    guard minutes > 0 else { return }
    let start = Date()
    let cpuStart = cpuSeconds()
    var tick = 0
    var peak = 0.0
    while Date().timeIntervalSince(start) < minutes * 60 {
        let load = readLoad()
        readProcessesOnce()
        if Double(tick) * seconds >= 60 || tick == 0 {
            readServices()
            if tick > 0 { writeMinute(load) }
            tick = 0
        }
        tick += 1
        peak = max(peak, footprintMB())
        Thread.sleep(forTimeInterval: seconds)
    }
    let wall = Date().timeIntervalSince(start)
    let cpu = cpuSeconds()
    let own = cpu.own - cpuStart.own
    let tools = cpu.tools - cpuStart.tools
    print("services printed in a round: \(printed)")
    print(String(format: "%@: %.0f s; own CPU %.2f s, tools %.2f s; together %.2f%% of one core; memory %.1f MB at most", name, wall, own, tools, (own + tools) / wall * 100, peak))
}

// `cost price`: what one reading of each kind costs, own CPU and the tool's together, as a mean of 20.
if CommandLine.arguments.dropFirst().first == "price" {
    func price(_ name: String, _ reading: () -> Void) {
        let before = cpuSeconds()
        let start = Date()
        for _ in 0..<20 { reading() }
        let after = cpuSeconds()
        let cpu = (after.own - before.own + after.tools - before.tools) / 20
        print(String(format: "%@: CPU %.0f ms (own %.0f, tool %.0f), %.0f ms long", name, cpu * 1000, (after.own - before.own) / 20 * 1000, (after.tools - before.tools) / 20 * 1000, Date().timeIntervalSince(start) / 20 * 1000))
    }
    price("the load") { _ = readLoad() }
    price("ps, all processes") { _ = readProcesses() }
    price("launchctl list") { _ = runTool("/bin/launchctl", ["list"]) }
    price("launchctl print of the user's domain") { _ = runTool("/bin/launchctl", ["print", "gui/\(me)"]) }
    price("launchctl print of one service") { _ = runTool("/bin/launchctl", ["print", "gui/\(me)/com.apple.Finder"]) }
    price("/usr/bin/true, an empty tool") { _ = runTool("/usr/bin/true", []) }
    price("the job dictionaries, in the process") { _ = jobDictionaries() }
    exit(0)
}

phase("quiet, a reading a minute", minutes: quiet, every: 60)
phase("busy, a reading every 5 seconds", minutes: busy, every: 5)
sqlite3_close(db)
let size = (try? FileManager.default.attributesOfItem(atPath: folder + "/record.db")[.size] as? Int) ?? 0
print("the record after \(Int(quiet + busy)) minutes: \(size / 1024) KB")
try? FileManager.default.removeItem(atPath: folder)
