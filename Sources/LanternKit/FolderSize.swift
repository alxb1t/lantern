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
    /// Nothing when the folder is not there, or cannot be opened, and when no file of it could be read while something
    /// was refused. An empty one has a size.
    func read(_ path: String) -> Reading<FolderSize>
}

/// The size of a folder, by the walk of the scan.
public struct FtsFolderSizeReader: FolderSizeReader {
    private let scanner: FtsFolderScanner

    public init() {
        self.init(scanner: FtsFolderScanner())
    }

    init(scanner: FtsFolderScanner) {
        self.scanner = scanner
    }

    public func read(_ path: String) -> Reading<FolderSize> {
        Reading(size(of: path), how: "fts")
    }

    private func size(of path: String) -> FolderSize? {
        // Nothing asks it to stop, so there is always an answer.
        guard case .read(let use) = scanner.measure(path, goesOn: { true })
        else { return nil }
        return FolderSize(bytes: use.bytes, refused: use.refused)
    }
}
