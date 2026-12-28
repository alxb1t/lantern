import Foundation

/// A Mac to read: a reader for each kind of value. A test makes one that is pretended, or puts one reader in the
/// place of another.
public struct Mac: Sendable {
    /// The id of the user who asks.
    public var user: UInt32
    /// That user's home folder, as a path that ends in no `/`.
    public var home: String
    public var load: any Reader<Load>
    public var processes: any Reader<[RunningProcess]>
    /// The services of the user's session.
    public var userServices: any Reader<[Service]>
    public var systemServices: any Reader<[Service]>
    /// One service at a time, in detail.
    public var serviceDetail: any ServiceDetailReader
    /// Who signed one program at a time.
    public var signature: any SignatureReader
    /// The file that defines one service at a time.
    public var definitions: any ServiceDefinitionReader
    public var disk: any Reader<Disk>
    /// The size of one folder at a time.
    public var folderSize: any FolderSizeReader
    /// The folders of a scan of the disk.
    public var folders: any FolderScanner
    /// Whether the Mac is on mains, and the charge: at once, and as often as one likes.
    public var power: any Reader<Power>
    /// The health of the battery: this starts a tool.
    public var battery: any Reader<Battery>
    /// The self-test and the wear of the SSD: this starts a tool.
    public var drive: any Reader<Drive>
    public var heat: any Reader<HeatState>
    public var temperatures: any Reader<Temperatures>
    public var memory: any Reader<Memory>
    public var pressure: any Reader<MemoryPressure>
    public var crashes: any Reader<Crashes>
    /// What this process itself costs the Mac.
    public var cost: any Reader<Cost>

    public init(
        user: UInt32, home: String, load: any Reader<Load>, processes: any Reader<[RunningProcess]>,
        userServices: any Reader<[Service]>, systemServices: any Reader<[Service]>,
        serviceDetail: any ServiceDetailReader, signature: any SignatureReader,
        definitions: any ServiceDefinitionReader, disk: any Reader<Disk>,
        folderSize: any FolderSizeReader, folders: any FolderScanner, power: any Reader<Power>,
        battery: any Reader<Battery>, drive: any Reader<Drive>, heat: any Reader<HeatState>,
        temperatures: any Reader<Temperatures>, memory: any Reader<Memory>,
        pressure: any Reader<MemoryPressure>, crashes: any Reader<Crashes>,
        cost: any Reader<Cost>
    ) {
        self.user = user
        self.home = home
        self.load = load
        self.processes = processes
        self.userServices = userServices
        self.systemServices = systemServices
        self.serviceDetail = serviceDetail
        self.signature = signature
        self.definitions = definitions
        self.disk = disk
        self.folderSize = folderSize
        self.folders = folders
        self.power = power
        self.battery = battery
        self.drive = drive
        self.heat = heat
        self.temperatures = temperatures
        self.memory = memory
        self.pressure = pressure
        self.crashes = crashes
        self.cost = cost
    }

    /// The Mac this runs on.
    public static var real: Mac {
        let tools = SystemToolRunner()
        let jobs = LaunchdJobs()
        return Mac(
            user: getuid(), home: NSHomeDirectory(), load: SystemLoadReader(),
            processes: PsProcessReader(tools: tools),
            userServices: JobServiceReader(domain: .user(getuid()), source: jobs),
            systemServices: JobServiceReader(domain: .system, source: jobs),
            serviceDetail: LaunchctlServiceReader(tools: tools),
            signature: SecuritySignatureReader(), definitions: PlistDefinitionReader(),
            disk: StatfsDiskReader(),
            folderSize: FtsFolderSizeReader(), folders: FtsFolderScanner(),
            power: PowerReader(sources: IOKitPowerSources()),
            battery: ProfilerBatteryReader(tools: tools, registry: IOKitBatteryRegistry()),
            drive: DriveReader(tools: tools, log: DrivePlugIn()), heat: ThermalStateReader(),
            temperatures: TemperatureReader(
                controller: ControllerSensors(), powerUnit: PowerUnitSensors()),
            memory: SysctlMemoryReader(), pressure: SysctlPressureReader(),
            crashes: CrashReportReader(), cost: OwnCostReader())
    }
}
