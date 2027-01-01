import LanternKit

/// Gives each folder, by its path, what a test fills in. The others are not there.
public struct PretendFolderScanner: FolderScanner {
    private let folders: [String: FolderAnswer]
    private let projects: [String: [DependencyProject]]

    /// The code folders that cannot be opened.
    private let unopened: Set<String>

    /// `projects` are those of each code folder, by its path.
    public init(
        _ folders: [String: FolderAnswer] = [:], projects: [String: [DependencyProject]] = [:],
        unopened: Set<String> = []
    ) {
        self.folders = folders
        self.projects = projects
        self.unopened = unopened
    }

    public func measure(_ path: String, goesOn: () -> Bool) -> FolderAnswer? {
        goesOn() ? folders[path] ?? .notFound : nil
    }

    public func projects(in codeFolder: String, goesOn: () -> Bool) -> [DependencyProject]? {
        goesOn() ? projects[codeFolder] ?? [] : nil
    }

    public func opens(_ path: String) -> Bool { !unopened.contains(path) }

    public func isFolder(_ path: String) -> Bool {
        projects[path] != nil || folders[path] != nil
    }

    public func isElsewhere(_ path: String) -> Bool { folders[path] == .notOnThisMac }
}
