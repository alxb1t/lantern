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
            if !visit(entry.pointee) { fts_set(walk, entry, FTS_SKIP) }
        }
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
