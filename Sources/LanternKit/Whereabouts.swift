import Darwin

/// Whether a folder is on this Mac, as the system says it without opening it (plan 11, D12). To list one that is not
/// would have macOS download it from a cloud provider, or read it over the network.
struct Whereabouts: Equatable, Sendable {
    /// Its list is not on the Mac: a folder of a cloud provider that is not downloaded.
    var isDataless = false
    /// A share of a server is on no volume of the Mac.
    var isOnALocalVolume = true

    var isElsewhere: Bool { isDataless || !isOnALocalVolume }
}

extension Whereabouts {
    /// By `st_flags` of the folder and `f_flags` of its volume.
    init(fileFlags: UInt32, volumeFlags: UInt32) {
        isDataless = fileFlags & UInt32(SF_DATALESS) != 0
        isOnALocalVolume = volumeFlags & UInt32(MNT_LOCAL) != 0
    }

    /// Of the folder at this path. One that the system says nothing of counts as here: the walk then says what is the
    /// matter with it.
    static func of(_ path: String) -> Whereabouts {
        var status = stat()
        // On a thread of a scan a look inside a folder that is not downloaded gives `EDEADLK` and fetches nothing.
        guard lstat(path, &status) == 0 else { return Whereabouts(isDataless: errno == EDEADLK) }
        // The walk follows no link, so where this one leads does not matter.
        guard status.st_mode & S_IFMT != S_IFLNK else { return Whereabouts() }
        var volume = statfs()
        guard statfs(path, &volume) == 0 else { return Whereabouts(isDataless: errno == EDEADLK) }
        return Whereabouts(fileFlags: status.st_flags, volumeFlags: volume.f_flags)
    }
}
