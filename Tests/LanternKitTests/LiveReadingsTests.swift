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
        let battery = ProfilerBatteryReader(tools: patientTools).read().value

        #expect((battery != nil) == (power.charge != nil))
        if let charge = power.charge { #expect((0...100).contains(charge)) }
        if let battery {
            #expect(battery.cycles >= 0 && battery.capacityPercent > 0)
            #expect(!battery.condition.isEmpty)
        }
    }

    /// GitHub's Mac has no drive of this kind, and a Mac may refuse the page of its own.
    @Test func drive() {
        let drive = DriveReader(tools: patientTools, log: DrivePlugIn()).read().value

        if let selfTest = drive?.selfTest { #expect(!selfTest.isEmpty) }
        // A page with something in it is understood.
        if let page = DrivePlugIn().page(), page.contains(where: { $0 != 0 }) {
            #expect(drive?.log != nil)
        }
    }

    @Test func heat() {
        #expect(ThermalStateReader().read().value != nil)
    }

    /// Each of the two kinds is asked, whichever the app would take. GitHub's Mac may have neither, and on
    /// another they may be called otherwise: what holds is the shape of a sensor.
    @Test func temperatures() {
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

    /// The room for swap may be none yet.
    @Test func memory() throws {
        let memory = try #require(SysctlMemoryReader().read().value)

        #expect(memory.bytes == Int(ProcessInfo.processInfo.physicalMemory))
        #expect((0...memory.swapBytes).contains(memory.swapUsedBytes))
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

    /// The whole of `make readings`. On GitHub it is printed too: the log of a run shows what that Mac gives.
    @Test func report() {
        let package = URL(filePath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let report = Mac.real.report(folder: package.appending(path: ".build").path)
        let lines = report.split(separator: "\n")

        for name in [
            "load", "processes", "user services", "system services", "one service", "disk",
            "one folder", "power", "battery", "SSD", "heat", "degrees", "memory", "crashes",
        ] {
            #expect(
                lines.contains { $0.hasPrefix("\(name) ") && $0.hasSuffix(" ms") },
                "No line for \(name)")
        }
        if ProcessInfo.processInfo.environment["CI"] != nil {
            print(report)
            print("WHAT IS BEHIND: a controller \(AppleSMC() != nil)")
            let controller = ControllerSensors()
            for source in [controller, controller, PowerUnitSensors()] as [any SensorSource] {
                let clock = ContinuousClock()
                let start = clock.now
                let sensors = source.sensors()
                print(
                    "\(sensors.count) sensors, with half a second in \(start.duration(to: clock.now))"
                )
                for sensor in sensors { print("  \(sensor.key) \(sensor.degrees)") }
            }
            print("a page of a drive: \(DrivePlugIn().page()?.count ?? 0) bytes")
            print("sources of power: \(IOKitPowerSources().descriptions()?.count ?? -1)")
            for part in [SystemTool.ProfilerData.battery, .drive] {
                let output = patientTools.run(.systemProfiler(part)).output ?? "nothing"
                for line in output.split(separator: "\n") where !line.contains("serial") {
                    print("  \(line)")
                }
            }
        }
    }
}
