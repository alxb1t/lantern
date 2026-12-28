import Darwin
import Foundation

/// The folders of a scan, by a walk through them with `fts`.
///
/// It counts as `du` does: the space on the disk, a file with several hard links once, a link itself and not what it
/// leads to, and nothing beyond the volume that it started on.
public struct FtsFolderScanner: FolderScanner {
    public init() {}

    public func measure(_ path: String, goesOn: () -> Bool) -> FolderAnswer? {
        var tally = FolderTally()
        switch tally.add(path, goesOn: goesOn) {
        case .done: return .read(tally.use(asOf: Date()))
        case .notFound: return .notFound
        case .notAllowed: return .notAllowed
        // What is cut off is no size.
        case .stopped, .cutOff: return nil
        }
    }

    public func projects(in codeFolder: String, goesOn: () -> Bool) -> [DependencyProject]? {
        ProjectSearch.projects(in: codeFolder, goesOn: goesOn)
    }

    public func isFolder(_ path: String) -> Bool {
        var status = stat()
        return lstat(path, &status) == 0 && status.st_mode & S_IFMT == S_IFDIR
    }
}

/// What one walk or more add up.
struct FolderTally {
    private var blocks = 0
    private var refused = 0
    /// The newest access or change of a file, in seconds.
    private var used: Int?
    /// The files with several links that are counted: nothing is kept of the others.
    private var linked: Set<FileID> = []

    /// Adds a folder with all that is below it. After another end than `done` the sums are no size of it, but for a
    /// folder that could not be opened, which has added nothing.
    mutating func add(_ path: String, goesOn: () -> Bool) -> FolderWalk.End {
        FolderWalk.through(path, goesOn: goesOn) { entry in
            take(entry)
            return true
        }
    }

    private mutating func take(_ entry: FTSENT) {
        // A folder comes twice, and is counted as the walk leaves it: one that is refused never is.
        if entry.kind == FTS_D { return }
        if entry.isRefusal {
            // What is gone since its folder was listed is no refusal.
            if entry.fts_errno != ENOENT { refused += 1 }
            return
        }
        guard let status = entry.fts_statp?.pointee else { return }
        if entry.kind != FTS_DP {
            if status.st_nlink > 1, !linked.insert(FileID(status)).inserted { return }
            // The dates of a folder say nothing: a look into it changes them.
            let newest = max(status.st_atimespec.tv_sec, status.st_mtimespec.tv_sec)
            used = max(used ?? Int(newest), Int(newest))
        }
        blocks += Int(status.st_blocks)
    }

    /// Nothing was used later than now, whatever its date says.
    func use(asOf now: Date) -> FolderUse {
        let lastUsed = used.map { min(Date(timeIntervalSince1970: TimeInterval($0)), now) }
        return FolderUse(bytes: blocks * 512, lastUsed: lastUsed, refused: refused)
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
