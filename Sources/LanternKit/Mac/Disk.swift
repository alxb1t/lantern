import Darwin

/// The volume that holds all that the user keeps, in bytes.
public struct Disk: Codable, Equatable, Sendable {
    package let bytes: Int
    /// What can still be written, as `df` shows it. What macOS could clear when it needs room is not counted.
    package let freeBytes: Int

    public init(bytes: Int, freeBytes: Int) {
        self.bytes = bytes
        self.freeBytes = freeBytes
    }
}

/// The disk, by what the system keeps of a mounted volume.
public struct StatfsDiskReader: Reader {
    private let volume: String
    private let status: @Sendable (String) -> statfs?

    /// Reads the data volume. The one at `/` is macOS itself, sealed, and says less of what is used.
    public init() {
        self.init(volume: "/System/Volumes/Data")
    }

    /// Reads the volume that holds this path.
    public init(volume: String) {
        self.init(volume: volume) { path in
            var status = statfs()
            return statfs(path, &status) == 0 ? status : nil
        }
    }

    /// Takes what the system keeps of a volume, by its path, from here.
    init(volume: String, status: @escaping @Sendable (String) -> statfs?) {
        self.volume = volume
        self.status = status
    }

    public func read() -> Reading<Disk> {
        let disk = status(volume).map {
            Disk(
                bytes: Int($0.f_blocks) * Int($0.f_bsize),
                freeBytes: Int($0.f_bavail) * Int($0.f_bsize))
        }
        return Reading(disk, how: "statfs")
    }
}
