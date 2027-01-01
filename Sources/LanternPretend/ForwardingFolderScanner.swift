import LanternKit

/// Passes every question on to another scanner. A test that wants to see or to change what is measured or searched
/// gives a closure for it: that gets the scanner behind, and asks it or not. A closure is called on the thread that
/// asked.
public struct ForwardingFolderScanner: FolderScanner {
    public typealias Measure = @Sendable (any FolderScanner, String, () -> Bool) -> FolderAnswer?
    public typealias Search =
        @Sendable (any FolderScanner, String, () -> Bool) -> [DependencyProject]?

    private let inner: any FolderScanner
    private let measuring: Measure
    private let searching: Search

    public init(
        _ inner: any FolderScanner,
        measure: @escaping Measure = { $0.measure($1, goesOn: $2) },
        projects: @escaping Search = { $0.projects(in: $1, goesOn: $2) }
    ) {
        self.inner = inner
        measuring = measure
        searching = projects
    }

    public func measure(_ path: String, goesOn: () -> Bool) -> FolderAnswer? {
        measuring(inner, path, goesOn)
    }

    public func projects(in codeFolder: String, goesOn: () -> Bool) -> [DependencyProject]? {
        searching(inner, codeFolder, goesOn)
    }

    public func isFolder(_ path: String) -> Bool { inner.isFolder(path) }

    public func opens(_ path: String) -> Bool { inner.opens(path) }

    public func isElsewhere(_ path: String) -> Bool { inner.isElsewhere(path) }
}
