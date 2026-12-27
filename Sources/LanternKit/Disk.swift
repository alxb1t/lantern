import Darwin

/// The volume that holds all that the user keeps, in bytes.
public struct Disk: Equatable, Sendable {
    public let bytes: Int
    /// What can still be written, as `df` shows it. What macOS could clear when it needs room is not counted.
    public let freeBytes: Int

    public init(bytes: Int, freeBytes: Int) {
        self.bytes = bytes
        self.freeBytes = freeBytes
    }
}

/// The disk, by what the system keeps of a mounted volume.
public struct StatfsDiskReader: Reader {
    private let volume: String

    /// Reads the data volume. The one at `/` is macOS itself, sealed, and says less of what is used.
    public init() {
        self.init(volume: "/System/Volumes/Data")
    }

    /// Reads the volume that holds this path.
    public init(volume: String) {
        self.volume = volume
    }

    public func read() -> Reading<Disk> {
        usleep(500_000)
        var kept = statfs()
        let isGiven = statfs(volume, &kept) == 0
        let blockBytes = Int(kept.f_bsize)
        return Reading(
            isGiven
                ? Disk(
                    bytes: Int(kept.f_blocks) * blockBytes,
                    freeBytes: Int(kept.f_bavail) * blockBytes) : nil,
            how: "statfs")
    }
}
