import Foundation

/// What a folder takes on disk with all that is below it, and when something in it was last used.
public struct FolderUse: Codable, Equatable, Sendable {
    /// The space on the disk, as `du` counts it, and not the length of the files.
    package let bytes: Int
    /// The newest access or change of any file inside. Nothing when there is no file.
    package let lastUsed: Date?
    /// How many of the folders and files below it could not be looked at: they are not in the size.
    package let refused: Int

    public init(bytes: Int, lastUsed: Date?, refused: Int = 0) {
        self.bytes = bytes
        self.lastUsed = lastUsed
        self.refused = refused
    }
}

/// What came of reading a folder.
public enum FolderAnswer: Codable, Equatable, Sendable {
    case read(FolderUse)
    /// It is there, and cannot be opened.
    case notAllowed
    case notFound
    /// It is not on this Mac, in a cloud folder or on a share of a server, and was not opened.
    case notOnThisMac
    /// An error cut the walk through it off: it has no size (plan 12, D12).
    case notRead

    /// What stands for the size of a folder that is not on this Mac.
    package static let notOnThisMacWords = "not on this Mac"
    /// What stands for the size of a folder that an error kept Lantern from reading to its end.
    package static let notReadWords = "not read"
}

/// A project with dependency folders in it.
public struct DependencyProject: Codable, Equatable, Sendable {
    /// The full path of its folder.
    public let path: String
    /// How many dependency folders it has.
    public let folders: Int
    /// What they take on disk together.
    package let bytes: Int
    /// The newest change of the files that are its own. Nothing when it has none.
    public let lastTouched: Date?

    public init(path: String, folders: Int, bytes: Int, lastTouched: Date?) {
        self.path = path
        self.folders = folders
        self.bytes = bytes
        self.lastTouched = lastTouched
    }

    public var name: String { path.split(separator: "/").last.map(String.init) ?? path }
}

/// Reads the folders of a scan: names, sizes and dates, and it opens no file. Who needs it takes this interface, never the
/// real form.
///
/// A reading blocks its thread until it is done. It asks `goesOn` again and again, and gives nothing when that says no.
public protocol FolderScanner: Sendable {
    func measure(_ path: String, goesOn: () -> Bool) -> FolderAnswer?
    /// The projects below a code folder that have dependency folders, in any order. None when it cannot be opened.
    func projects(in codeFolder: String, goesOn: () -> Bool) -> [DependencyProject]?
    /// Whether a folder is there, and no link to one.
    func isFolder(_ path: String) -> Bool
    /// Whether a folder is not on this Mac, so that it is not to be opened.
    func isElsewhere(_ path: String) -> Bool
    /// Whether a code folder can be opened: it is such a folder, and its list can be read.
    func opens(_ path: String) -> Bool
}

extension FolderScanner {
    public func opens(_ path: String) -> Bool { true }

    public func isElsewhere(_ path: String) -> Bool { false }
}

/// What a scan found in one of the known places.
public struct PlaceReading: Codable, Equatable, Sendable {
    package let answer: FolderAnswer
    /// When it was read.
    public let date: Date

    public init(_ answer: FolderAnswer, date: Date) {
        self.answer = answer
        self.date = date
    }

    public var use: FolderUse? {
        if case .read(let use) = answer { use } else { nil }
    }
}

/// What a full scan found.
public struct DiskScan: Codable, Equatable, Sendable {
    public let start: Date
    public let end: Date
    /// Each of the known places.
    public var places: [KnownPlace: PlaceReading]
    public var projects: [DependencyProject]
    /// The code folders that it has read, as full paths. Nothing for a scan of an older Lantern, which does not say.
    public var codeFolders: [String]?
    /// The code folders that it could not open: they are not among those that it has read.
    public var unreadableFolders: [String]
    /// The code folders that are not on this Mac: nor are they among those that it has read.
    public var foldersElsewhere: [String]
    /// The code folders whose search an error cut off: nor are they among those that it has read.
    public var foldersCutOff: [String]

    public init(
        start: Date, end: Date, places: [KnownPlace: PlaceReading], projects: [DependencyProject],
        codeFolders: [String]? = nil, unreadableFolders: [String] = [],
        foldersElsewhere: [String] = [], foldersCutOff: [String] = []
    ) {
        self.start = start
        self.end = end
        self.places = places
        self.projects = projects
        self.codeFolders = codeFolders
        self.unreadableFolders = unreadableFolders
        self.foldersElsewhere = foldersElsewhere
        self.foldersCutOff = foldersCutOff
    }
}

/// How far a scan is.
public struct ScanProgress: Equatable, Sendable {
    /// The known places in the order in which it reads them.
    public let order: [KnownPlace]
    /// Those that it has read.
    public var read: [KnownPlace: PlaceReading]
    /// The one that it reads now. Nothing while it reads the code folders, which come after them.
    public var reading: KnownPlace?

    public init(
        order: [KnownPlace], read: [KnownPlace: PlaceReading] = [:], reading: KnownPlace? = nil
    ) {
        self.order = order
        self.read = read
        self.reading = reading
    }
}

/// All that the engine knows of the disk, for the Disk view.
public struct DiskState: Equatable, Sendable {
    public var disk: Answer<Disk>
    /// The folders in which projects are looked for, as full paths.
    public var codeFolders: [String]
    /// The last full scan. Nothing before the first.
    public var last: DiskScan?
    /// Nothing while no scan runs.
    public var progress: ScanProgress?

    public init(
        disk: Answer<Disk> = .notReadYet, codeFolders: [String] = [], last: DiskScan? = nil,
        progress: ScanProgress? = nil
    ) {
        self.disk = disk
        self.codeFolders = codeFolders
        self.last = last
        self.progress = progress
    }
}
