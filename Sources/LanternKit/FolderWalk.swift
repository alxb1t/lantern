import Darwin

/// One walk through a folder with `fts`: it reads names, sizes and dates, and opens no file. It does not follow a
/// link, also when the path that is asked for is one, and goes nowhere beyond the volume that it started on. It holds
/// no list of what it has seen.
enum FolderWalk {
    enum End {
        case done
        /// `goesOn` has said no.
        case stopped
        case notFound
        /// The folder that was asked for is there, and cannot be opened.
        case notAllowed
        /// An error has ended the walk in its middle: what it has added up so far is no size.
        case cutOff
    }

    /// Without `FTS_NOCHDIR` the walk would move the working folder of the whole app.
    static let options = FTS_PHYSICAL | FTS_XDEV | FTS_NOCHDIR

    /// Gives `visit` each entry below this path and the folder itself. A folder comes twice, when the walk enters it
    /// and when it leaves it. On entering, `visit` can say no: then the walk does not go into it, and leaves it next.
    /// Nor does it go into a folder that is no longer the one that it saw.
    ///
    /// `goesOn` is asked before each entry.
    static func through(
        _ path: String, goesOn: () -> Bool, visit: (FTSENT) -> Bool
    ) -> End {
        guard goesOn() else { return .stopped }
        let root = strdup(path)
        defer { free(root) }
        guard let walk = fts_open([root, nil], options, nil)
        else { return failure(errno) }
        defer { fts_close(walk) }

        while true {
            errno = 0
            guard let entry = fts_read(walk) else { return errno == 0 ? .done : .cutOff }
            guard goesOn() else { return .stopped }
            if entry.pointee.fts_level == FTS_ROOTLEVEL, entry.pointee.isRefusal {
                return failure(entry.pointee.fts_errno)
            }
            // Looked at after `visit`, as near as can be to the moment in which the walk opens it.
            if !visit(entry.pointee) || entry.pointee.kind == FTS_D && !isAsSeen(entry.pointee) {
                fts_set(walk, entry, FTS_SKIP)
            }
        }
    }

    /// Whether the folder that the walk is about to open is still the one that it saw (plan 11, R1-11). `fts` opens it
    /// by its path, and follows a link that a program has put there since: what lies behind it is no part of the folder
    /// that was asked for. This narrows the moment in which that can be done, and does not end it.
    private static func isAsSeen(_ entry: FTSENT) -> Bool {
        var now = stat()
        guard let seen = entry.fts_statp?.pointee, lstat(entry.fts_path, &now) == 0 else {
            return false
        }
        return now.st_mode & S_IFMT == S_IFDIR && now.st_dev == seen.st_dev
            && now.st_ino == seen.st_ino
    }

    private static func failure(_ error: Int32) -> End {
        error == ENOENT || error == ENOTDIR ? .notFound : .notAllowed
    }
}

extension FTSENT {
    var kind: Int32 { Int32(fts_info) }

    /// An entry that could not be looked at, or a folder that could not be opened.
    var isRefusal: Bool { kind == FTS_DNR || kind == FTS_ERR || kind == FTS_NS }

    /// The last part of its path. Good only while the walk stands on it.
    var name: String {
        let path: UnsafeMutablePointer<CChar> = fts_path
        let slash = strrchr(path, Int32(UInt8(ascii: "/")))
        return String(cString: slash.map { $0 + 1 } ?? path)
    }
}
