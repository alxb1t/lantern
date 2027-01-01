import Foundation
import Testing

@testable import LanternKit

/// The system's own tools, with a minute in place of two seconds: a slow Mac is no failure here.
private let patientTools = SystemToolRunner(toolsUnder: "", limit: .seconds(60))

/// GitHub sets `CI`. The reports are printed there, for the log of a run.
private let isGitHubs = ProcessInfo.processInfo.environment["CI"] != nil

/// What macOS says of whether it runs in a virtual machine: 1 where it does, and nothing where it does not say.
private let virtualMachineKey: Int32? = {
    var value: Int32 = 0
    var size = MemoryLayout<Int32>.size
    guard sysctlbyname("kern.hv_vmm_present", &value, &size, nil, 0) == 0 else { return nil }
    return value
}()

/// A virtual Mac, as GitHub's is, lists no drive in System Information, and has no controller (plan 13, D9).
private let isVirtual = virtualMachineKey == 1

/// Readings of the Mac that the tests run on, whatever Mac it is.
struct LiveReadings {
    /// Which of the tests below are skipped goes by this, so the log of a run shows it.
    @Test func whetherTheMacIsVirtualIsSaid() {
        print("kern.hv_vmm_present: \(virtualMachineKey.map { "\($0)" } ?? "not said")")
    }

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

    /// Every Mac runs services of the system. A user may have no session, and then none of their own.
    @Test func services() throws {
        let jobs = LaunchdJobs()
        let system = try #require(JobServiceReader(domain: .system, source: jobs).read().value)
        let user = JobServiceReader(domain: .user(getuid()), source: jobs).read().value ?? []

        #expect(system.contains { $0.processID != nil })
        for service in system + user {
            #expect(!service.label.isEmpty && !service.label.hasPrefix("application."))
            if let id = service.processID { #expect(id > 0) }
            if case .signal(let number) = service.lastExit { #expect((1..<32).contains(number)) }
        }
    }

    @Test func theServicesOfAnotherUserAreNotGiven() {
        #expect(LaunchdJobs().jobs(of: .user(getuid() + 1)) == nil)
    }

    @Test func oneService() throws {
        let jobs = LaunchdJobs()
        let services = [ServiceDomain.system, .user(getuid())].flatMap {
            JobServiceReader(domain: $0, source: jobs).read().value ?? []
        }
        let reader = LaunchctlServiceReader(tools: patientTools)

        // A service may end between the list and its print: one that runs and says all is enough.
        #expect(
            services.lazy.filter { $0.domain == .system && $0.processID != nil }
                .compactMap { reader.read($0.label, in: $0.domain).value }
                .contains {
                    $0.state == "running" && $0.runs ?? 0 >= 1 && $0.lastExit != nil
                        && $0.program?.hasPrefix("/") == true
                        && $0.definition?.hasPrefix("/") == true
                })
        for (domain, services) in Dictionary(grouping: services, by: \.domain) {
            #expect(
                services.contains { reader.read($0.label, in: domain).value?.runs != nil },
                "No service of \(domain) is printed")
        }
    }

    /// launchd writes the path, the state and the program of a service once, before the first block: a print of a Mac's
    /// own service is never taken for one that a service wrote lines into, which has no state (plan 11, R1-3).
    @Test func noServiceOfThisMacIsTakenForOneThatWroteIntoItsPrint() {
        let jobs = LaunchdJobs()
        let services = [ServiceDomain.system, .user(getuid())].flatMap {
            JobServiceReader(domain: $0, source: jobs).read().value ?? []
        }
        let reader = LaunchctlServiceReader(tools: patientTools)

        // One that has ended since the list was read has no print, and says nothing.
        let doubted = services.filter {
            let detail = reader.read($0.label, in: $0.domain).value
            return detail != nil && detail?.state == nil
        }
        #expect(doubted.map(\.label) == [])
    }

    @Test func disk() throws {
        let disk = try #require(StatfsDiskReader().read().value)

        let volume = try FileManager.default.attributesOfFileSystem(forPath: "/System/Volumes/Data")
        #expect(disk.bytes == volume[.systemSize] as? Int)
        #expect((0..<disk.bytes).contains(disk.freeBytes))
    }

    /// A folder of macOS itself: sealed, so that it does not change between two looks, and with programs that
    /// have many names.
    @Test func folderSize() throws {
        let folder = "/usr/bin"
        let below = try #require(FileManager.default.subpaths(atPath: folder))
        var blocks: [ino_t: Int] = [:]
        for path in [folder] + below.map({ "\(folder)/\($0)" }) {
            let status = try status(ofPath: path)
            blocks[status.st_ino] = Int(status.st_blocks)
        }

        let size = try #require(FtsFolderSizeReader().read(folder).value)
        #expect(size == FolderSize(bytes: blocks.values.reduce(0, +) * 512, refused: 0))
        #expect(size.bytes > 0)
    }

    /// A Mac on a desk, and GitHub's, has no battery: then neither reader finds one.
    @Test func battery() throws {
        let power = try #require(PowerReader(sources: IOKitPowerSources()).read().value)
        let battery = ProfilerBatteryReader(tools: patientTools, registry: IOKitBatteryRegistry())
            .read().value

        #expect((battery != nil) == (power.charge != nil))
        if let charge = power.charge { #expect((0...100).contains(charge)) }
        if let battery {
            #expect(battery.cycles >= 0 && battery.capacityPercent > 0)
            #expect(!battery.condition.isEmpty)
            if let designCycles = battery.designCycles { #expect(designCycles > 0) }
        }
    }

    /// Every Mac has an SSD of its own. It may refuse its page: then the reading says at which step.
    @Test(.disabled(if: isVirtual, "A virtual Mac lists no SSD"))
    func drive() throws {
        let reading = DriveReader(tools: patientTools, log: DrivePlugIn()).read()
        let drive = try #require(reading.value, "\(reading.how)")

        let selfTest = try #require(drive.selfTest)
        #expect(!selfTest.isEmpty)
        // A page with something in it is understood.
        let hasPage = DrivePlugIn().answers().contains {
            if case .page(let page) = $0 { page.contains { $0 != 0 } } else { false }
        }
        if hasPage { #expect(drive.log != nil, "\(reading.how)") }
    }

    @Test func heat() {
        #expect(ThermalStateReader().read().value != nil)
    }

    /// Each of the two kinds is asked, whichever the app would take: what holds on any Mac is the shape of a
    /// sensor.
    @Test(.disabled(if: isVirtual, "A virtual Mac has no sensor"))
    func temperatures() {
        let controller = ControllerSensors()
        for source in [controller, PowerUnitSensors()] as [any SensorSource] {
            for sensor in source.sensors() { #expect(!sensor.key.isEmpty) }
        }
        for sensor in controller.sensors() {
            #expect(sensor.key.hasPrefix("T") && sensor.key.utf8.count == 4)
        }

        let temperatures = TemperatureReader(controller: controller, powerUnit: PowerUnitSensors())
            .read().value
        if let temperatures {
            #expect(!temperatures.sensors.isEmpty)
            #expect(temperatures.sensors.allSatisfy { $0.degrees > 0 && $0.degrees < 150 })
        }
    }

    /// Where the cores are known to have keys, their degrees are there.
    @Test(
        .disabled(if: isVirtual, "A virtual Mac has no sensor"),
        .enabled(if: areTheCoresKnown, "The keys of this chip are not known"))
    func theDegreesOfTheCores() throws {
        let reading = TemperatureReader(
            controller: ControllerSensors(), powerUnit: PowerUnitSensors()
        ).read()

        let temperatures = try #require(reading.value, "\(reading.how)")
        #expect(temperatures.source == .controller)
        #expect(temperatures.hottestCore != nil)
    }

    /// The room for swap may be none yet.
    @Test func memory() throws {
        let memory = try #require(SysctlMemoryReader().read().value)

        #expect(memory.bytes == Int(ProcessInfo.processInfo.physicalMemory))
        #expect((0...memory.swapBytes).contains(memory.swapUsedBytes))
    }

    @Test func pressure() {
        #expect(SysctlPressureReader().read().value != nil)
    }

    /// There may be none, and a folder may be closed to who runs the tests.
    @Test func crashes() {
        let crashes = CrashReportReader().read().value

        for report in crashes?.reports ?? [] {
            #expect(!report.process.isEmpty)
            #expect(report.date > Date() - 31 * 86_400)
        }
    }

    @Test(arguments: [
        SystemTool.ps, .launchctlPrint(.system), .systemProfiler(.battery), .systemProfiler(.drive),
    ])
    func tools(tool: SystemTool) {
        #expect(patientTools.run(tool).output?.isEmpty == false)
    }

    /// The whole of `make health`. On GitHub it is printed too.
    @Test func healthReport() {
        let report = Mac.real.healthReport(clock: .system)
        let lines = report.split(separator: "\n")

        #expect(lines.count == 5)
        for (line, name) in zip(lines, ["Battery", "SSD", "Heat", "Memory", "Crashes"]) {
            #expect(line.hasPrefix("\(name) "), "No line for \(name)")
        }
        if isGitHubs { print(report) }
    }

    /// The whole of `make readings`. On GitHub it is printed too: the log of a run shows what that Mac gives.
    @Test func report() {
        let report = Mac.real.report(folder: packageFolder.appending(path: ".build").path)
        let lines = report.split(separator: "\n")

        for name in [
            "load", "processes", "user services", "system services", "one service", "disk",
            "one folder", "power", "battery", "SSD", "heat", "degrees", "memory", "pressure",
            "crashes",
        ] {
            #expect(
                lines.contains { $0.hasPrefix("\(name) ") && $0.hasSuffix(" ms") },
                "No line for \(name)")
        }
        if isGitHubs { print(report) }
    }
}

/// By the table of the app Stats, the chips of these names have keys that begin with `Tp` or `Te` on their cores.
/// A later chip may name them otherwise, and then its Mac gives no degrees of a core.
private var areTheCoresKnown: Bool {
    var chip = [UInt8](repeating: 0, count: 256)
    var size = chip.count
    guard sysctlbyname("machdep.cpu.brand_string", &chip, &size, nil, 0) == 0 else { return false }
    return String(decoding: chip.prefix { $0 != 0 }, as: UTF8.self)
        .range(of: "^Apple M[1-6]( (Pro|Max|Ultra))?$", options: .regularExpression) != nil
}
