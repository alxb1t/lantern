import Foundation
import LanternKit

extension Mac {
    /// The user of the pretend Mac.
    public static let pretendUser: UInt32 = 501
    /// Their home folder, which no Mac has.
    public static let pretendHome = "/Users/loom"

    /// A Mac on which a test says what it needs to, and all else is quiet and in order.
    public static func pretend(
        load: Load? = .pretend, processes: [RunningProcess]? = .pretend,
        userServices: [Service]? = .pretendOfUser, systemServices: [Service]? = .pretendOfSystem,
        serviceDetails: [String: ServiceDetail] = ["com.acme.loom": .pretend],
        teams: [String: String] = [:], definitions: [String: ServiceDefinition] = [:],
        disk: Disk? = .pretend, folderSizes: [String: FolderSize] = [:],
        folders: any FolderScanner = PretendFolderScanner(),
        power: Power? = .pretend, battery: Battery? = .pretend,
        drive: Drive? = .pretend, heat: HeatState? = .nominal,
        temperatures: Temperatures? = .pretend,
        memory: Memory? = .pretend, pressure: MemoryPressure? = .normal,
        crashes: Crashes? = .pretend, cost: Cost? = .pretend
    ) -> Mac {
        Mac(
            user: pretendUser, home: pretendHome, load: PretendReader(load),
            processes: PretendReader(processes),
            userServices: PretendReader(userServices),
            systemServices: PretendReader(systemServices),
            serviceDetail: PretendServiceDetailReader(serviceDetails),
            signature: PretendSignatureReader(teams),
            definitions: PretendDefinitionReader(definitions),
            disk: PretendReader(disk), folderSize: PretendFolderSizeReader(folderSizes),
            folders: folders,
            power: PretendReader(power), battery: PretendReader(battery),
            drive: PretendReader(drive), heat: PretendReader(heat),
            temperatures: PretendReader(temperatures),
            memory: PretendReader(memory), pressure: PretendReader(pressure),
            crashes: PretendReader(crashes), cost: PretendReader(cost))
    }
}

extension Load {
    public static let pretend = Load(
        oneMinute: 1.5, fiveMinutes: 2, fifteenMinutes: 2.25, cores: 8)
}

extension [RunningProcess] {
    public static let pretend = [
        RunningProcess(
            id: 1, parent: 0, user: 0, residentBytes: 16_777_216, cpuTime: .seconds(720),
            path: "/sbin/launchd"),
        RunningProcess(
            id: 310, parent: 1, user: 88, residentBytes: 67_108_864, cpuTime: .seconds(3_723),
            path: "/usr/libexec/shuttled"),
        RunningProcess(
            id: 412, parent: 1, user: Mac.pretendUser, residentBytes: 268_435_456,
            cpuTime: .milliseconds(62_500),
            path: "/Applications/Loom Studio.app/Contents/MacOS/Loom Studio"),
    ]
}

extension [Service] {
    public static let pretendOfUser = [
        Service(
            label: "com.acme.loom", domain: .user(Mac.pretendUser), processID: 412,
            lastExit: .never, program: "/opt/acme/bin/loom",
            arguments: ["/opt/acme/bin/loom", "--warp"], startsOnDemand: false)
    ]
    public static let pretendOfSystem = [
        Service(
            label: "com.apple.shuttled", domain: .system, processID: nil, lastExit: .signal(9),
            program: "/usr/libexec/shuttled", arguments: [], startsOnDemand: true)
    ]
}

extension ServiceDetail {
    public static let pretend = ServiceDetail(
        definition: "/Library/LaunchAgents/com.acme.loom.plist", state: "running",
        program: "/opt/acme/bin/loom", runs: 1, lastExit: .never)
}

extension Disk {
    public static let pretend = Disk(bytes: 500_000_000_000, freeBytes: 200_000_000_000)
}

extension Power {
    public static let pretend = Power(isOnMains: true, charge: 100)
}

extension Battery {
    public static let pretend = Battery(cycles: 120, capacityPercent: 96, condition: "Good")
}

extension Drive {
    public static let pretend = Drive(
        selfTest: "Verified",
        log: DriveLog(criticalWarning: 0, percentageUsed: 2, bytesWritten: 8_000_000_000_000))
}

extension Temperatures {
    public static let pretend = Temperatures(
        source: .controller,
        sensors: [Sensor(key: "Tp01", degrees: 42), Sensor(key: "Te04", degrees: 40)])
}

extension Memory {
    public static let pretend = Memory(bytes: 17_179_869_184, swapBytes: 0, swapUsedBytes: 0)
}

extension Crashes {
    public static let pretend = Crashes(reports: [], unreadable: [])
}

extension Cost {
    public static let pretend = Cost(
        own: .seconds(2), tools: .seconds(1), memoryBytes: 12_582_912, mostMemoryBytes: 16_777_216)
}
