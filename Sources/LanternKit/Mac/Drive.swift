/// The SSD of the Mac. Each of the two comes from a place of its own, and may be missing alone.
public struct Drive: Codable, Equatable, Sendable {
    /// What the drive's self-test says, in macOS's own word: `Verified` when all is well.
    package let selfTest: String?
    /// What the drive itself keeps of its use.
    package let log: DriveLog?

    public init(selfTest: String?, log: DriveLog?) {
        self.selfTest = selfTest
        self.log = log
    }
}

/// What a drive keeps of its use, from its page on health.
public struct DriveLog: Codable, Equatable, Sendable {
    /// One bit for each thing that is wrong, such as little spare room or heat. 0 when nothing is.
    package let criticalWarning: UInt8
    /// The wear, in percent of what the drive is made to bear. It goes past 100.
    package let percentageUsed: Int
    package let bytesWritten: Int

    public init(criticalWarning: UInt8, percentageUsed: Int, bytesWritten: Int) {
        self.criticalWarning = criticalWarning
        self.percentageUsed = percentageUsed
        self.bytesWritten = bytesWritten
    }
}

/// What comes of asking a drive for the page on health that it keeps.
public enum DriveAnswer: Equatable, Sendable {
    /// The page as NVMe lays it out.
    case page([UInt8])
    /// The step that gave up, with IOKit's code. A refusal is `0xe00002c1`, not privileged, or `0xe00002e2`, not
    /// permitted. A fault of the reader is `no plug-in, 0xe00002c7`, for macOS then knows no plug-in by that id; `no
    /// interface`; `an empty plug-in` or `interface`; `a page that cannot be right`; or `no drive to ask` where `ioreg`
    /// does list one. Any other can be either, above all `no plug-in, 0xe00002be`: a plug-in that cannot start always
    /// gives that code, whatever kept it.
    case nothing(why: String)
}

/// Asks the drives of the Mac for their pages on health.
public protocol DriveLogSource: Sendable {
    /// An answer of each drive that says it has such a page, but for external ones. There may be more of them
    /// than the Mac has drives, when macOS lists a part of a drive beside it.
    func answers() -> [DriveAnswer]
}

/// The self-test through `system_profiler`, and the wear from the drive itself.
public struct DriveReader: Reader {
    private let tools: any ToolRunner
    private let log: any DriveLogSource

    public init(tools: any ToolRunner, log: any DriveLogSource) {
        self.tools = tools
        self.log = log
    }

    public func read() -> Reading<Drive> {
        let controllers: [DriveController]? = tools.entries(of: .drive)
        // A drive that can be detached is not the Mac's own.
        let own = controllers?.lazy.flatMap { $0.drives ?? [] }.first { $0.isDetachable != "yes" }
        let (log, how) = readLog()
        let drive = Drive(selfTest: own?.selfTest, log: log)
        return Reading(
            drive.selfTest == nil && drive.log == nil ? nil : drive,
            how: "\(SystemTool.ProfilerData.drive.how), \(how)")
    }

    /// The first page that can be right, and the interface. Without one, the interface with what each drive
    /// gave in its place.
    private func readLog() -> (DriveLog?, how: String) {
        let interface = "IONVMeSMARTInterface"
        var reasons: [String] = []
        for answer in log.answers() {
            switch answer {
            case .page(let page):
                if let log = DriveLog(page: page) { return (log, interface) }
                reasons.append("a page that cannot be right")
            case .nothing(let why): reasons.append(why)
            }
        }
        if reasons.isEmpty { reasons = ["no drive to ask"] }
        return (nil, "\(interface) (\(reasons.joined(separator: "; ")))")
    }
}

/// One entry of `SPNVMeDataType`.
private struct DriveController: Decodable {
    let drives: [Entry]?

    enum CodingKeys: String, CodingKey {
        case drives = "_items"
    }

    struct Entry: Decodable {
        let selfTest: String?
        /// `yes` or `no`.
        let isDetachable: String?

        enum CodingKeys: String, CodingKey {
            case selfTest = "smart_status"
            case isDetachable = "detachable_drive"
        }
    }
}

extension DriveLog {
    /// Reads log page 02h of the NVMe specification, *SMART / Health Information*. Its numbers begin with the
    /// lowest byte.
    fileprivate init?(page: [UInt8]) {
        // A page in which nothing is filled in is no drive without wear.
        guard page.count >= 512, page.contains(where: { $0 != 0 }) else { return nil }
        // The data written, 16 bytes: a count of 1000 blocks of 512 bytes, whatever the drive's blocks are.
        guard page[56..<64].allSatisfy({ $0 == 0 }) else { return nil }
        let units = page[48..<56].reversed().reduce(UInt64(0)) { $0 << 8 | UInt64($1) }
        let (bytes, isTooMuch) = units.multipliedReportingOverflow(by: 512_000)
        guard !isTooMuch, let bytesWritten = Int(exactly: bytes) else { return nil }
        self.init(
            criticalWarning: page[0], percentageUsed: Int(page[5]), bytesWritten: bytesWritten)
    }
}
