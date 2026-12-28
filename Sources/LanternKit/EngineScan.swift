import Foundation

/// What the engine keeps of the disk between two questions.
struct ScanState {
    /// The folders in which projects are looked for. Nothing until they are looked for.
    var codeFolders: [String]?
}

/// The scan of the disk. None of it holds up the round.
extension Engine {
    /// All that is known of the disk.
    public var diskState: DiskState {
        DiskState(
            disk: Answer(health.disk?.value, isAsked: isHealthAsked),
            codeFolders: scanState.codeFolders ?? [])
    }

    /// Looks for the usual code folders, when the settings do not say which there are: once.
    func lookForCodeFolders() {
        guard scanState.codeFolders == nil else { return }
        let found = Settings.usualCodeFolders.sorted().map { "\(home)/\($0)" }
            .filter { folders.isFolder($0) }
        scanState.codeFolders = found
        tryToWrite { try Settings.keep(codeFolders: found, in: folder) }
    }
}
