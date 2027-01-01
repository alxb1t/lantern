import Darwin
import Foundation

/// The folders of a scan, by a walk through them with `fts`.
///
/// It counts as `du` does: the space on the disk, a file with several hard links once, a link itself and not what it
/// leads to, and nothing beyond the volume that it started on. A folder that is not on this Mac it does not open.
public struct FtsFolderScanner: FolderScanner {
    private let whereabouts: @Sendable (String) -> Whereabouts

    public init() {
        self.init(whereabouts: Whereabouts.of)
    }

    /// Takes what the system says of where a folder is from here.
    init(whereabouts: @escaping @Sendable (String) -> Whereabouts) {
        self.whereabouts = whereabouts
    }

    public func isElsewhere(_ path: String) -> Bool { whereabouts(path).isElsewhere }

    public func measure(_ path: String, goesOn: () -> Bool) -> FolderAnswer? {
        if isElsewhere(path) { return .notOnThisMac }
        var tally = FolderTally()
        switch tally.add(path, goesOn: goesOn) {
        // Nothing of it could be read while something was refused: a size of nothing would say that it is empty.
        case .done: return tally.isShutOut ? .notAllowed : .read(tally.use(asOf: Date()))
        case .notFound: return .notFound
        case .notAllowed: return .notAllowed
        // What is cut off is no size.
        case .stopped, .cutOff: return nil
        }
    }

    public func projects(in codeFolder: String, goesOn: () -> Bool) -> [DependencyProject]? {
        isElsewhere(codeFolder) ? [] : ProjectSearch.projects(in: codeFolder, goesOn: goesOn)
    }

    public func isFolder(_ path: String) -> Bool {
        var status = stat()
        return lstat(path, &status) == 0 && status.st_mode & S_IFMT == S_IFDIR
    }

    public func opens(_ path: String) -> Bool {
        guard !isElsewhere(path), isFolder(path), let list = opendir(path) else { return false }
        closedir(list)
        return true
    }
}

/// What one walk or more add up.
struct FolderTally {
    private var blocks = 0
    private var refused = 0
    /// The newest access or change of a file.
    private var used = NewestDate()
    private var hasFiles = false
    /// The files with several links that are counted: nothing is kept of the others. So many at the most: past them such a
    /// file is counted each time it is seen, so that a size is too high at the worst, and never too low (plan 12, D11).
    private var linked: Set<FileID> = []
    private let mostLinked: Int

    init(mostLinked: Int = Limits.mostLinkedFiles) {
        self.mostLinked = mostLinked
    }

    /// For the tests: how many of them are kept in mind. It only grows.
    var linkedKept: Int { linked.count }

    /// Something was refused, and no file was read.
    var isShutOut: Bool { refused > 0 && !hasFiles }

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
            if status.st_nlink > 1 {
                let file = FileID(status)
                if linked.contains(file) { return }
                if linked.count < mostLinked { linked.insert(file) }
            }
            // The dates of a folder say nothing: a look into it changes them.
            hasFiles = true
            let now = time(nil)
            used.add(Int(status.st_atimespec.tv_sec), now: now)
            used.add(Int(status.st_mtimespec.tv_sec), now: now)
        }
        blocks += Int(status.st_blocks)
    }

    func use(asOf now: Date) -> FolderUse {
        FolderUse(bytes: blocks * 512, lastUsed: used.date(asOf: now), refused: refused)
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
