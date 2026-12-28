/// The folders of a scan, by a walk through them with `fts`.
public struct FtsFolderScanner: FolderScanner {
    public init() {}

    // The walk itself is not written yet: until then no folder can be opened.
    public func measure(_ path: String, goesOn: () -> Bool) -> FolderAnswer? { .notAllowed }
    public func projects(in codeFolder: String, goesOn: () -> Bool) -> [DependencyProject]? { [] }
    public func isFolder(_ path: String) -> Bool { false }
}
