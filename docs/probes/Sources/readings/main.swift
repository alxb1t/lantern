import Darwin
import Foundation
import IOKit
import IOKit.ps
import ProbeKit
import Security

// Every reading the app will show, read as the app will read it. It prints counts and figures, and no names
// of the owner's software beyond what a line needs.

func section(_ title: String) { print("\n== \(title)") }
func ms(_ seconds: Double) -> String { String(format: "%.0f ms", seconds * 1000) }

// 1. Load and cores.
section("load")
var load = [Double](repeating: 0, count: 3)
getloadavg(&load, 3)
print("load \(load.map { String(format: "%.2f", $0) }), cores \(ProcessInfo.processInfo.activeProcessorCount)")

// 2. Processes of every user, through ps.
section("processes")
let (procs, psSeconds) = readProcesses()
let me = getuid()
let byPid = Dictionary(uniqueKeysWithValues: procs.map { ($0.pid, $0) })
print("ps: \(procs.count) processes in \(ms(psSeconds)); \(procs.filter { $0.user != me }.count) of other users")
print("with CPU time above 0: \(procs.filter { $0.cpu > 0 }.count); with a path: \(procs.filter { $0.path.hasPrefix("/") }.count)")
var apps = 0, system = 0, none = 0, byParent = 0
for proc in procs {
    switch app(of: proc, among: byPid) {
    case "macOS"?: system += 1
    case .some:
        apps += 1
        if !proc.path.contains(".app/") { byParent += 1 }
    case nil: none += 1
    }
}
print("app of a process: \(apps) an app (\(byParent) of them through a parent), \(system) macOS, \(none) nothing")
let names = Set(procs.map(\.name))
print("distinct names: \(names.count)")

// 3. Services, through launchctl alone.
section("services")
let userDomain = runTool("/bin/launchctl", ["print", "gui/\(me)"])
let systemDomain = runTool("/bin/launchctl", ["print", "system"])
func servicesOf(_ domain: String) -> [(label: String, pid: String, status: String)] {
    // The block `services = { pid status label }` of a domain.
    var inside = false
    var rows: [(String, String, String)] = []
    for line in domain.split(separator: "\n") {
        let text = line.trimmingCharacters(in: .whitespaces)
        if text == "services = {" { inside = true; continue }
        if inside && text == "}" { break }
        guard inside else { continue }
        let parts = text.split(whereSeparator: { $0 == " " || $0 == "\t" })
        if parts.count >= 3 { rows.append((String(parts[2]), String(parts[0]), String(parts[1]))) }
    }
    return rows
}
let userServices = servicesOf(userDomain.out)
let systemServices = servicesOf(systemDomain.out)
print("user domain: status \(userDomain.status), \(userServices.count) services in \(ms(userDomain.seconds))")
print("system domain, without a password: status \(systemDomain.status), \(systemServices.count) services in \(ms(systemDomain.seconds))")
func isApple(_ label: String) -> Bool { label.hasPrefix("com.apple.") }
let others = userServices.filter { !isApple($0.label) && !$0.label.hasPrefix("application.") }
print("user domain: \(others.count) not Apple's, \(userServices.filter { $0.label.hasPrefix("application.") }.count) are running apps")
let statuses = Dictionary(grouping: userServices, by: \.status).mapValues(\.count)
print("second column of the domain's list, which is not the exit status: \(statuses.sorted { $0.value > $1.value }.map { "\($0.key): \($0.value)" }.joined(separator: ", "))")

func field(_ name: String, in text: String) -> String? {
    for line in text.split(separator: "\n") {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix(name + " = ") { return String(trimmed.dropFirst(name.count + 3)) }
    }
    return nil
}
var total = 0.0, withRuns = 0, withPath = 0, withProgram = 0, slowest = 0.0
var failing: [String] = []
for service in others {
    let one = runTool("/bin/launchctl", ["print", "gui/\(me)/\(service.label)"])
    total += one.seconds
    slowest = max(slowest, one.seconds)
    if field("runs", in: one.out) != nil { withRuns += 1 }
    if field("path", in: one.out) != nil { withPath += 1 }
    if field("program", in: one.out) != nil { withProgram += 1 }
    if let code = field("last exit code", in: one.out), code != "0", !code.hasPrefix("(never") {
        failing.append("runs \(field("runs", in: one.out) ?? "?"), last exit code \(code), state \(field("state", in: one.out) ?? "?")")
    }
}
print("print of each service that is not Apple's: \(others.count) in \(ms(total)), slowest \(ms(slowest))")
print("  give runs: \(withRuns), a definition file: \(withPath), a program: \(withProgram)")
print("  with a failed last run: \(failing.count) \(failing)")
let sample = userServices.filter { isApple($0.label) }.prefix(40)
var sampleSeconds = 0.0
for service in sample { sampleSeconds += runTool("/bin/launchctl", ["print", "gui/\(me)/\(service.label)"]).seconds }
let appleCount = userServices.filter { isApple($0.label) }.count
print("Apple's: \(sample.count) printed in \(ms(sampleSeconds)); all \(appleCount) would take about \(ms(sampleSeconds / Double(max(sample.count, 1)) * Double(appleCount)))")
if let first = systemServices.first(where: { isApple($0.label) }) {
    let one = runTool("/bin/launchctl", ["print", "system/\(first.label)"])
    print("a system service, without a password: status \(one.status), runs \(field("runs", in: one.out) ?? "none"), state \(field("state", in: one.out) ?? "none")")
}

// Whether a program is signed by a developer: the code-signing interface, read-only.
func team(of path: String) -> String {
    var code: SecStaticCode?
    guard SecStaticCodeCreateWithPath(URL(fileURLWithPath: path) as CFURL, [], &code) == errSecSuccess, let code
    else { return "no code object" }
    var info: CFDictionary?
    guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
        let dict = info as? [String: Any]
    else { return "no signing information" }
    if let team = dict[kSecCodeInfoTeamIdentifier as String] as? String { return "team \(team.count) characters" }
    return dict[kSecCodeInfoIdentifier as String] == nil ? "not signed" : "signed, no team"
}
let script = NSTemporaryDirectory() + "lantern-probe-script.sh"
try? "#!/bin/sh\necho\n".write(toFile: script, atomically: true, encoding: .utf8)
print("signature of /bin/zsh: \(team(of: "/bin/zsh")); of a shell script: \(team(of: script))")
try? FileManager.default.removeItem(atPath: script)
if let chrome = ["/Applications/Google Chrome.app", "/Applications/Docker.app"].first(where: FileManager.default.fileExists) {
    print("signature of an app from a developer: \(team(of: chrome))")
}

// 4. Battery.
section("battery")
let battery = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
if battery != 0 {
    var props: Unmanaged<CFMutableDictionary>?
    IORegistryEntryCreateCFProperties(battery, &props, kCFAllocatorDefault, 0)
    if let d = props?.takeRetainedValue() as? [String: Any] {
        for key in ["CycleCount", "DesignCycleCount9C", "DesignCapacity", "AppleRawMaxCapacity", "NominalChargeCapacity", "ExternalConnected", "IsCharging"] {
            print("registry \(key) = \(d[key] ?? "-")")
        }
        for (key, value) in d where key.lowercased().contains("health") || key.lowercased().contains("condition") || key.lowercased().contains("service") {
            print("registry \(key) = \(value)")
        }
    }
} else {
    print("no battery in the registry")
}
let power = runTool("/usr/sbin/system_profiler", ["SPPowerDataType", "-json"], limit: 10)
if let json = try? JSONSerialization.jsonObject(with: Data(power.out.utf8)) as? [String: Any],
    let items = json["SPPowerDataType"] as? [[String: Any]]
{
    for item in items {
        if let health = item["sppower_battery_health_info"] as? [String: Any] {
            print("system_profiler in \(ms(power.seconds)): \(health)")
        }
    }
} else {
    print("system_profiler gave nothing: status \(power.status), \(ms(power.seconds))")
}
if let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() {
    let source = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String? ?? "?"
    print("power comes from: \(source)")
}

// 5. SSD.
section("SSD")
let nvme = runTool("/usr/sbin/system_profiler", ["SPNVMeDataType", "-json"], limit: 10)
if let json = try? JSONSerialization.jsonObject(with: Data(nvme.out.utf8)) as? [String: Any],
    let buses = json["SPNVMeDataType"] as? [[String: Any]]
{
    for bus in buses {
        for drive in bus["_items"] as? [[String: Any]] ?? [] {
            print("system_profiler in \(ms(nvme.seconds)): S.M.A.R.T. \(drive["smart_status"] ?? "-"), keys \(drive.keys.sorted())")
        }
    }
}
print("wear: not tried in code; the design reads `Wear: not available.`")

// 6. Heat: the thermal state, and the degrees of each sensor.
section("heat")
print("thermal state \(ProcessInfo.processInfo.thermalState.rawValue) (0 nominal, 1 fair, 2 serious, 3 critical)")

@_silgen_name("IOHIDEventSystemClientCreate")
func IOHIDEventSystemClientCreate(_ allocator: CFAllocator?) -> Unmanaged<AnyObject>?
@_silgen_name("IOHIDEventSystemClientSetMatching")
func IOHIDEventSystemClientSetMatching(_ client: AnyObject, _ matching: CFDictionary) -> Int32
@_silgen_name("IOHIDEventSystemClientCopyServices")
func IOHIDEventSystemClientCopyServices(_ client: AnyObject) -> Unmanaged<CFArray>?
@_silgen_name("IOHIDServiceClientCopyProperty")
func IOHIDServiceClientCopyProperty(_ service: AnyObject, _ key: CFString) -> Unmanaged<CFTypeRef>?
@_silgen_name("IOHIDServiceClientCopyEvent")
func IOHIDServiceClientCopyEvent(_ service: AnyObject, _ type: Int64, _ options: Int32, _ timestamp: Int64)
    -> Unmanaged<AnyObject>?
@_silgen_name("IOHIDEventGetFloatValue")
func IOHIDEventGetFloatValue(_ event: AnyObject, _ field: Int32) -> Double

let temperature: Int64 = 15
if let client = IOHIDEventSystemClientCreate(kCFAllocatorDefault)?.takeRetainedValue() {
    _ = IOHIDEventSystemClientSetMatching(client, ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5] as CFDictionary)
    let services = IOHIDEventSystemClientCopyServices(client)?.takeRetainedValue() as? [AnyObject] ?? []
    var groups: [String: [Double]] = [:]
    for service in services {
        let name = IOHIDServiceClientCopyProperty(service, "Product" as CFString)?.takeRetainedValue() as? String ?? "?"
        guard let event = IOHIDServiceClientCopyEvent(service, temperature, 0, 0)?.takeRetainedValue() else { continue }
        let value = IOHIDEventGetFloatValue(event, Int32(temperature << 16))
        guard value > 0, value < 150 else { continue }
        // Sensors of one kind differ in their last number only.
        let kind = name.replacingOccurrences(of: #"\d+$"#, with: "#", options: .regularExpression)
        groups[kind, default: []].append(value)
    }
    print("\(services.count) sensors; \(groups.values.map(\.count).reduce(0, +)) give degrees")
    for (kind, values) in groups.sorted(by: { ($0.value.max() ?? 0) > ($1.value.max() ?? 0) }) {
        print(String(format: "  %@: %d, hottest %.1f, mean %.1f", kind, values.count, values.max() ?? 0, values.reduce(0, +) / Double(values.count)))
    }
} else {
    print("degrees: no client")
}

let smc = smcTemperatures()
print("SMC: \(smc.note); \(smc.values.count) temperature keys answer")
let families = Dictionary(grouping: smc.values, by: { String($0.key.prefix(2)) })
for (family, values) in families.sorted(by: { $0.key < $1.key }) {
    let degrees = values.map(\.degrees)
    print(String(format: "  %@: %d keys, hottest %.1f, mean %.1f  %@", family, values.count, degrees.max() ?? 0, degrees.reduce(0, +) / Double(degrees.count), values.map(\.key).sorted().prefix(12).joined(separator: " ")))
}

// 7. Memory.
section("memory")
var swap = xsw_usage()
var size = MemoryLayout<xsw_usage>.size
sysctlbyname("vm.swapusage", &swap, &size, nil, 0)
var level: Int32 = 0
var levelSize = MemoryLayout<Int32>.size
let got = sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &levelSize, nil, 0)
print("swap \(swap.xsu_used / 1_048_576) of \(swap.xsu_total / 1_048_576) MB; pressure level \(level) (1 normal, 2 warning, 4 critical), sysctl returned \(got)")

// 8. Crash reports of the last 30 days: the kind is in the first line of each report.
section("crash reports")
let month = Date().addingTimeInterval(-30 * 86400)
for folder in [NSHomeDirectory() + "/Library/Logs/DiagnosticReports", "/Library/Logs/DiagnosticReports"] {
    let names = FileManager.default.enumerator(atPath: folder)?.compactMap { $0 as? String } ?? []
    var kinds: [String: Int] = [:]
    var unread = 0
    for name in names where name.hasSuffix(".ips") {
        let path = folder + "/" + name
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: path),
            let changed = attributes[.modificationDate] as? Date, changed > month
        else { continue }
        guard let handle = FileHandle(forReadingAtPath: path) else { unread += 1; continue }
        let head = String(decoding: handle.readData(ofLength: 600), as: UTF8.self)
        try? handle.close()
        let kind = head.range(of: #""bug_type":"(\d+)""#, options: .regularExpression).map { String(head[$0]) } ?? "no kind"
        kinds[kind + (name.contains("/") ? ", in a folder below" : ""), default: 0] += 1
    }
    let where_ = folder.hasPrefix("/Library") ? "the system's" : "the user's"
    print("\(where_): \(names.count) files, in 30 days by kind \(kinds.sorted { $0.key < $1.key }), not readable \(unread)")
}

// 9. Disk: free space, two ways.
section("disk")
var fs = statfs()
statfs("/System/Volumes/Data", &fs)
let block = UInt64(fs.f_bsize)
print(String(format: "statfs: %.1f GB free of %.1f GB", Double(fs.f_bavail * block) / 1e9, Double(fs.f_blocks * block) / 1e9))
if let values = try? URL(fileURLWithPath: "/System/Volumes/Data").resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey]) {
    print(String(format: "Foundation: %.1f GB free, %.1f GB with what macOS could clear", Double(values.volumeAvailableCapacity ?? 0) / 1e9, Double(values.volumeAvailableCapacityForImportantUsage ?? 0) / 1e9))
}
