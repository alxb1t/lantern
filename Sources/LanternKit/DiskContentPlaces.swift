import Foundation

extension DiskContent {
    /// A row of the known places.
    public struct Place: Equatable, Sendable {
        /// What stands before the name.
        public enum Sign: Sendable {
            case none, read, reading, waiting, locked
        }

        public let place: KnownPlace
        public let name: String
        /// As it is shown, from the home folder on.
        public let path: String
        public let fullPath: String
        public let sign: Sign
        /// The words in the column of the size, which may be `not allowed`, `not found` or `not on this Mac`. Empty when
        /// nothing is known.
        public let size: String
        /// The words in the column of the last use.
        public let used: String
        /// The words in the column `Read`, which is there while it scans.
        public let read: String
        /// From an older scan, or not to be had: then the size is soft.
        public let isSoft: Bool
        public let isNameSoft: Bool
        /// Old and large: it stands out by weight.
        public let isOld: Bool
        /// `Show in Finder` and `Copy path`.
        public let hasButtons: Bool
        public let offersSettings: Bool
        /// It is not on this Mac: its words for the size are long.
        public let isElsewhere: Bool
        /// The line below the row, of one that was not read to its end. Not while a scan runs.
        public let note: String?
        public let isCopied: Bool
        /// What it takes on disk, as far as it is known.
        let bytes: Int

        /// One sentence for VoiceOver.
        public var spoken: String {
            // The path whole: what the row shows may have lost its middle.
            var said = [name, "~/\(place.folder)"]
            if !size.isEmpty { said.append(size) }
            if !used.isEmpty { said.append(used == "empty" ? used : "last used \(used)") }
            // A place that this scan was refused has its lock, and the time of that.
            if sign == .read || (sign == .locked && !read.isEmpty) {
                said.append("read at \(read)")
            } else if !read.isEmpty {
                said.append(read)
            }
            return said.joined(separator: ", ")
        }

        init(
            _ place: KnownPlace, last: DiskScan?, progress: ScanProgress?, home: String,
            copied: String?, now: Date, clock: ClockStyle
        ) {
            let new = progress?.read[place]
            let reading = new ?? last?.places[place]
            self.place = place
            name = place.name
            path = Self.shortened("~/\(place.folder)")
            fullPath = place.path(in: home)
            isCopied = copied == fullPath
            var sign = Sign.none
            var column = ""
            if progress != nil {
                if let new {
                    sign = .read
                    column = clock.words(for: new.date)
                } else {
                    let isNow = progress?.reading == place
                    sign = isNow ? .reading : .waiting
                    column = isNow ? "reading" : "waiting"
                }
            }
            var size = ""
            var used = ""
            var bytes = 0
            var isOld = false
            var isNameSoft = false
            var hasButtons = true
            var isRefused = false
            var isElsewhere = false
            var isCutOff = false
            switch reading?.answer {
            case .read(let use):
                if let lastUsed = use.lastUsed, use.bytes > 0 {
                    bytes = use.bytes
                    size = BytesInWords.onDisk(bytes)
                    let days = clock.days(from: lastUsed, to: now)
                    used = ClockStyle.age(days: days)
                    isOld = bytes >= Self.largeBytes && days >= ClockStyle.oldDays
                } else {
                    size = BytesInWords.onDisk(0)
                    used = "empty"
                }
            case .notFound:
                size = "not found"
                isNameSoft = true
                hasButtons = false
            // As one that is not found (plan 11, D12).
            case .notOnThisMac:
                size = DiskContent.notOnThisMac
                isElsewhere = true
                isNameSoft = true
                hasButtons = false
            // Nothing says how large it is, and nothing is to be allowed (plan 12, D12).
            case .notRead:
                size = DiskContent.notRead
                isCutOff = true
                hasButtons = false
            case .notAllowed:
                size = "not allowed"
                // While it scans, a place that is waited for or read says so: the lock is for one that this scan was
                // refused.
                if progress == nil || new != nil { sign = .locked }
                isRefused = true
                hasButtons = false
            case nil: break
            }
            self.sign = sign
            read = column
            self.size = size
            self.used = used
            self.bytes = bytes
            self.isOld = isOld
            self.isNameSoft = isNameSoft
            self.hasButtons = hasButtons
            self.isElsewhere = isElsewhere
            offersSettings = isRefused && progress == nil
            note = isCutOff && progress == nil ? DiskContent.notReadLine : nil
            // The refusal and the absence are soft; so is what waits to be read again.
            isSoft =
                reading == nil || isRefused || isCutOff || isNameSoft
                || (progress != nil && new == nil)
        }

        /// A place of this size or more, unused for long, stands out.
        private static let largeBytes = 5_000_000_000
        /// A path longer than this loses the folders in its middle.
        private static let longestPath = 32

        /// As a path is shown, here and for a project: a long one loses the folders in its middle.
        static func shortened(_ path: String) -> String {
            let parts = path.split(separator: "/")
            guard path.count > longestPath, parts.count > 3 else { return path }
            // One from the root of the disk keeps its slash.
            let root = path.hasPrefix("/") ? "/" : ""
            return "\(root)\(parts[0])/\(parts[1])/…/\(parts[parts.count - 1])"
        }
    }

    /// By size and then by name; then an empty one, one without a size, as one that is not found, one that is not
    /// allowed. While a scan runs
    /// nothing changes its place, but for one that is refused. A scan reads the places in this order, too; the first
    /// one in the order of `KnownPlace`.
    static func order(last: DiskScan?, progress: ScanProgress?) -> [KnownPlace] {
        var order = KnownPlace.allCases
        if let last {
            func rank(_ place: KnownPlace) -> (Int, Int, String) {
                switch last.places[place]?.answer {
                case .read(let use):
                    use.bytes > 0 && use.lastUsed != nil
                        ? (0, -use.bytes, place.name) : (1, 0, place.name)
                case nil, .notFound, .notOnThisMac, .notRead: (2, 0, place.name)
                case .notAllowed: (3, 0, place.name)
                }
            }
            order.sort { rank($0) < rank($1) }
        }
        let refused = order.filter {
            (progress?.read[$0] ?? last?.places[$0])?.answer == .notAllowed
        }
        return order.filter { !refused.contains($0) } + refused
    }
}
