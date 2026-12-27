import Darwin

/// What a folder takes on disk, with all that is below it.
public struct FolderSize: Equatable, Sendable {
    /// The space on the disk, as `du` counts it, and not the length of the files.
    public let bytes: Int
    /// How many of the folders and files below it macOS did not let the app look at: they are not in the size.
    public let refused: Int

    public init(bytes: Int, refused: Int) {
        self.bytes = bytes
        self.refused = refused
    }
}

/// The size of one folder. Who needs it takes this interface, never the real form.
///
/// A reading blocks its thread until all that is below the folder is counted.
public protocol FolderSizeReader: Sendable {
    /// Nothing when the folder is not there, or cannot be opened. An empty one has a size.
    func read(_ path: String) -> Reading<FolderSize>
}

/// The size of a folder, by a walk through it that reads names and sizes, and opens no file.
///
/// It counts as `du` does: a file with several hard links once, a link itself and not what it leads to, also
/// when the path that is asked for is one, and nothing beyond the volume that it started on.
public struct FtsFolderSizeReader: FolderSizeReader {
    public init() {}

    public func read(_ path: String) -> Reading<FolderSize> {
        usleep(500_000)
        return Reading(size(of: path), how: "fts")
    }

    private func size(of path: String) -> FolderSize? {
        let root = strdup(path)
        defer { free(root) }
        // Without `FTS_NOCHDIR` the walk would move the working folder of the whole app.
        guard let walk = fts_open([root, nil], FTS_PHYSICAL | FTS_XDEV | FTS_NOCHDIR, nil)
        else { return nil }
        defer { fts_close(walk) }

        var (blocks, refused) = (0, 0)
        var linked: Set<FileID> = []
        while let entry = fts_read(walk)?.pointee {
            switch Int32(entry.fts_info) {
            case FTS_D:
                // A folder comes twice, and is counted as the walk leaves it: one that is refused never is.
                continue
            case FTS_DNR, FTS_ERR, FTS_NS:
                if entry.fts_level == FTS_ROOTLEVEL { return nil }
                // What is gone since its folder was listed is no refusal.
                if entry.fts_errno != ENOENT { refused += 1 }
            default:
                guard let status = entry.fts_statp?.pointee else { continue }
                if entry.fts_info != FTS_DP, status.st_nlink > 1,
                    !linked.insert(FileID(status)).inserted
                {
                    continue
                }
                blocks += Int(status.st_blocks)
            }
        }
        // The walk ends with 0 here. Anything else has cut it off, and what is counted is no size.
        return errno == 0 ? FolderSize(bytes: blocks * 512, refused: refused) : nil
    }
}

/// What tells one file from another, whatever its names are.
private struct FileID: Hashable {
    let device: dev_t
    let inode: ino_t

    init(_ status: stat) {
        device = status.st_dev
        inode = status.st_ino
    }
}
