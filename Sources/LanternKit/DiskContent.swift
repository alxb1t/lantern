import Foundation

/// By what the projects are ranked.
public enum DiskSort: CaseIterable, Sendable {
    case size, untouched

    public var name: String {
        switch self {
        case .size: "Size"
        case .untouched: "Untouched"
        }
    }
}

/// What the user does in the Disk view. A path is a full one.
public enum DiskStep: Equatable, Sendable {
    case rescan
    case sort(DiskSort)
    /// The list of the projects is shown whole.
    case showMore
    case showInFinder(String)
    case copyPath(String)
    case openSystemSettings
}

/// What the Disk view says, and in which order, and none of how it looks: `docs/design/SPEC.md`, section 5.3.
public struct DiskContent: Equatable, Sendable {
    /// Such as `Scanned today 09:12`.
    public let header: String
    public let isScanning: Bool
    /// The one large number. Nothing without a reading of the disk: then `noFigure` stands there.
    public let figure: Figure?
    public let noFigure: String
    /// How far the scan is, from 0 to 1. Nothing while no scan runs.
    public let progress: Double?
    /// The line under the progress, when a scan runs over older sizes.
    public let greyNote: String?
    /// Nothing without a reading of the disk.
    public let panel: Panel?
    /// The headers of the known places: name, size, last used and, while it scans, `Read`.
    public let columnTitles: [String]
    public let places: [Place]
    /// Whether a place is not allowed: the columns are then others.
    public let hasNotAllowed: Bool
    /// The line under the list, for a place that is not allowed.
    public let notAllowedLine: String?
    /// Nothing before the first full scan.
    public let dependencies: Dependencies?

    /// What stands for the size of a folder that is not on this Mac.
    public static let notOnThisMac = "not on this Mac"
    /// What stands for the size of a folder that an error kept Lantern from reading to its end, and the line below it.
    public static let notRead = "not read"
    public static let notReadLine = "Lantern could not read this folder to its end."
    public static let rescanTitle = "Rescan"
    public static let showInFinderTitle = "Show in Finder"
    public static let copyPathTitle = "Copy path"
    public static let copiedTitle = "Copied"
    public static let openSettingsTitle = "Open System Settings"
    public static let settingsTitle = "Settings"

    public struct Figure: Equatable, Sendable {
        public let number: String
        public let words: String

        public init(number: String, words: String) {
            self.number = number
            self.words = words
        }
    }

    /// The panel with the key and the two bars.
    public struct Panel: Equatable, Sendable {
        public let key: [Key]
        /// Nothing unless the disk is low: then the edge is coloured.
        public let status: Status?
        /// What the upper bar shows of the whole disk: the known places, and the rest that is used. Before the first
        /// scan there are no known places.
        public let knownShare: Double
        public let otherShare: Double
        /// The parts of the lower bar, none before the first scan.
        public let parts: [Part]
        /// What VoiceOver says of the bar.
        public let spoken: String
    }

    public struct Key: Equatable, Sendable {
        public enum Kind: Sendable { case known, other, used, free }

        public let kind: Kind
        public let title: String
        public let size: String
        /// The state of the free space when it is not *ok*, and its word.
        public let status: Status?
        public let word: String?
    }

    public struct Part: Equatable, Sendable {
        public let place: KnownPlace
        public let name: String
        public let tooltip: String
        public let bytes: Int
        /// Not read yet in the scan that runs.
        public let isSoft: Bool
    }

    /// `home` is the home folder, in which the known places are. `copied` is the path that was copied a moment ago.
    public init(
        _ state: DiskState, now: Date, home: String, sort: DiskSort = .size, isLong: Bool = false,
        copied: String? = nil, clock: ClockStyle = .system
    ) {
        let progress = state.progress
        let last = state.last
        isScanning = progress != nil
        self.progress = progress.map {
            $0.order.isEmpty ? 0 : Double($0.read.count) / Double($0.order.count)
        }
        if let progress {
            header = "Scanning, \(progress.read.count) of \(progress.order.count) places"
            greyNote = last.map {
                "Grey sizes are from \(clock.momentWords(for: $0.end, seenFrom: now)), until each folder is read again."
            }
        } else {
            greyNote = nil
            header =
                last.map { "Scanned \(clock.scanWords(for: $0.end, seenFrom: now))" }
                ?? "Not scanned yet"
        }
        let order = Self.order(last: last, progress: progress)
        places = order.map {
            Place(
                $0, last: last, progress: progress, home: home, copied: copied, now: now,
                clock: clock)
        }
        columnTitles = ["Known places", "Size", "Last used", progress == nil ? "" : "Read"]
        hasNotAllowed = places.contains { $0.sign == .locked }
        notAllowedLine =
            places.contains { $0.offersSettings }
            ? "macOS has not let Lantern read this folder. Its size is counted in everything else."
            : nil
        if case .read(let disk) = state.disk {
            figure = Figure(
                number: BytesInWords.onDisk(disk.freeBytes),
                words: "free of \(BytesInWords.onDisk(disk.bytes))")
            panel = Panel(disk, places: places, hasSizes: last != nil)
        } else {
            figure = nil
            panel = nil
        }
        noFigure = state.disk == .notAvailable ? "not available" : "reading"
        dependencies = last.map {
            Dependencies(
                $0.projects, codeFolders: state.codeFolders,
                unread: progress == nil ? $0.unread(of: state.codeFolders) : [],
                unreadable: $0.unreadableFolders, elsewhere: $0.foldersElsewhere,
                cutOff: $0.foldersCutOff, home: home,
                sort: sort, isLong: isLong, now: now, clock: clock)
        }
    }
}

extension DiskContent.Panel {
    fileprivate init(_ disk: Disk, places: [DiskContent.Place], hasSizes: Bool) {
        let used = max(0, disk.bytes - disk.freeBytes)
        let known = places.reduce(0) { $0 + $1.bytes }
        let other = max(0, used - known)
        let whole = Double(max(disk.bytes, 1))
        let status = disk.status == .ok ? nil : disk.status
        func key(_ kind: DiskContent.Key.Kind, _ title: String, _ bytes: Int) -> DiskContent.Key {
            let isFree = kind == .free
            return DiskContent.Key(
                kind: kind, title: title, size: BytesInWords.onDisk(bytes),
                status: isFree ? status : nil, word: isFree ? status.map { "\($0)" } : nil)
        }
        let free = key(.free, "Free", disk.freeBytes)
        let usedWords = BytesInWords.onDisk(used)
        self.status = status
        if hasSizes {
            self.key = [
                key(.known, "Known places", known), key(.other, "Everything else", other), free,
            ]
            knownShare = min(1, Double(known) / whole)
            otherShare = min(1 - knownShare, Double(other) / whole)
            parts = places.filter { $0.bytes > 0 }.map { place in
                DiskContent.Part(
                    place: place.place, name: place.place.shortName,
                    tooltip: "\(place.name), \(BytesInWords.onDisk(place.bytes))",
                    bytes: place.bytes, isSoft: place.sign == .reading || place.sign == .waiting)
            }
            spoken =
                "Disk: \(usedWords) used, of which known places \(BytesInWords.onDisk(known)); \(free.size) free"
        } else {
            self.key = [key(.used, "Used", used), free]
            knownShare = 0
            otherShare = min(1, Double(used) / whole)
            parts = []
            spoken = "Disk: \(usedWords) used; \(free.size) free"
        }
    }
}
