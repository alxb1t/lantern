import Foundation

/// A Mac to read: a reader for each kind of value. A test makes one that is pretended.
public struct Mac: Sendable {
    /// The id of the user who asks.
    public let user: UInt32
    public let load: any Reader<Load>
    public let processes: any Reader<[RunningProcess]>
    /// The services of the user's session.
    public let userServices: any Reader<[Service]>
    public let systemServices: any Reader<[Service]>
    /// One service at a time, in detail.
    public let serviceDetail: any ServiceDetailReader
    public let disk: any Reader<Disk>
    /// The size of one folder at a time.
    public let folderSize: any FolderSizeReader
    /// Whether the Mac is on mains, and the charge: at once, and as often as one likes.
    public let power: any Reader<Power>
    /// The health of the battery: this starts a tool.
    public let battery: any Reader<Battery>
    /// The self-test and the wear of the SSD: this starts a tool.
    public let drive: any Reader<Drive>
    public let heat: any Reader<HeatState>
    public let temperatures: any Reader<Temperatures>
    public let memory: any Reader<Memory>
    public let crashes: any Reader<Crashes>

    public init(
        user: UInt32, load: any Reader<Load>, processes: any Reader<[RunningProcess]>,
        userServices: any Reader<[Service]>, systemServices: any Reader<[Service]>,
        serviceDetail: any ServiceDetailReader, disk: any Reader<Disk>,
        folderSize: any FolderSizeReader, power: any Reader<Power>,
        battery: any Reader<Battery>, drive: any Reader<Drive>, heat: any Reader<HeatState>,
        temperatures: any Reader<Temperatures>, memory: any Reader<Memory>,
        crashes: any Reader<Crashes>
    ) {
        self.user = user
        self.load = load
        self.processes = processes
        self.userServices = userServices
        self.systemServices = systemServices
        self.serviceDetail = serviceDetail
        self.disk = disk
        self.folderSize = folderSize
        self.power = power
        self.battery = battery
        self.drive = drive
        self.heat = heat
        self.temperatures = temperatures
        self.memory = memory
        self.crashes = crashes
    }

    /// The Mac this runs on.
    public static var real: Mac {
        let tools = SystemToolRunner()
        let jobs = LaunchdJobs()
        return Mac(
            user: getuid(), load: SystemLoadReader(), processes: PsProcessReader(tools: tools),
            userServices: JobServiceReader(domain: .user(getuid()), source: jobs),
            systemServices: JobServiceReader(domain: .system, source: jobs),
            serviceDetail: LaunchctlServiceReader(tools: tools), disk: StatfsDiskReader(),
            folderSize: FtsFolderSizeReader(), power: PowerReader(sources: IOKitPowerSources()),
            battery: ProfilerBatteryReader(tools: tools),
            drive: DriveReader(tools: tools, log: DrivePlugIn()), heat: ThermalStateReader(),
            temperatures: TemperatureReader(
                controller: ControllerSensors(), powerUnit: PowerUnitSensors()),
            memory: SysctlMemoryReader(),
            crashes: CrashReportReader())
    }
}
