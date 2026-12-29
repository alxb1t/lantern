/// The folders in which projects are looked for, each by its full path without a slash at the end.
enum CodeFolder {
    static func plain(_ path: String) -> String {
        var path = path
        while path.count > 1, path.hasSuffix("/") { path.removeLast() }
        return path
    }

    /// Whether the path is that of the folder, or of something below it.
    static func lies(_ path: String, in folder: String) -> Bool {
        path == folder || path.hasPrefix(folder == "/" ? folder : folder + "/")
    }

    /// As it is written: `~/Code`.
    static func name(of path: String, home: String) -> String {
        lies(path, in: home) ? "~" + path.dropFirst(home.count) : path
    }
}

extension DiskScan {
    /// Those of these folders that it has not read, by itself or with one around it. None for a scan that does not say
    /// what it has read.
    func unread(of folders: [String]) -> [String] {
        guard let codeFolders else { return [] }
        return folders.filter { folder in
            !codeFolders.contains { CodeFolder.lies(folder, in: $0) }
        }
    }
}

extension Settings {
    mutating func add(codeFolders new: [String]) {
        var folders = codeFolders ?? []
        for folder in new.map(CodeFolder.plain) where !folders.contains(folder) {
            folders.append(folder)
        }
        codeFolders = folders
    }
}
