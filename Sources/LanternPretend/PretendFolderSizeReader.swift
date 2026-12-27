import LanternKit

/// Gives each folder, by its path, the size that a test fills in. The others cannot be opened.
public struct PretendFolderSizeReader: FolderSizeReader {
    private let sizes: [String: FolderSize]

    public init(_ sizes: [String: FolderSize]) {
        self.sizes = sizes
    }

    public func read(_ path: String) -> Reading<FolderSize> {
        Reading(sizes[path], how: "pretended")
    }
}
