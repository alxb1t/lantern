import Darwin
import Foundation

/// The search of a code folder for the projects with dependency folders (plan 05, D1, D4, D5, D6). One walk of it
/// gives all of them. It keeps of each folder that it is in what that one has added up, and no list of files.
final class ProjectSearch {
    /// What lies directly in the code folder is on level 1. Nothing below this level is looked at, but a dependency
    /// folder on it is measured whole.
    private static let deepest = 8

    /// A folder that the walk is in.
    private struct Folder {
        let path: String
        /// Such a folder is a project.
        let hasGit: Bool
        /// The newest change of a file below it, in seconds, but for what is in `.git` and in dependency folders.
        var touched: Int?
        /// The dependency folders that it has as a project.
        var dependencyFolders = 0
        var tally = FolderTally()
    }

    /// The code folder first, then each folder on the way down.
    private var open: [Folder] = []
    private var found: [DependencyProject] = []
    /// A dependency folder could not be measured to its end.
    private var isCutShort = false

    /// Nothing when the code folder cannot be opened, and when the search is cut off.
    static func projects(in codeFolder: String, goesOn: () -> Bool) -> [DependencyProject]? {
        let search = ProjectSearch()
        let end = FolderWalk.through(
            codeFolder, goesOn: { !search.isCutShort && goesOn() },
            visit: { search.take($0, goesOn: goesOn) })
        return end == .done ? search.found : nil
    }

    /// Whether the walk is to go into it, when it is a folder.
    private func take(_ entry: FTSENT, goesOn: () -> Bool) -> Bool {
        let level = Int(entry.fts_level)
        if entry.kind == FTS_D { return enter(entry, level: level, goesOn: goesOn) }
        // A folder that was not gone into comes here too, as it is left, and as what could not be opened.
        if open.count == level + 1, entry.kind == FTS_DP || entry.isRefusal {
            leave()
        } else if level > 0, entry.kind != FTS_DP, !entry.isRefusal, entry.name != ".git" {
            if let status = entry.fts_statp?.pointee {
                touch(Int(status.st_mtimespec.tv_sec))
            }
        }
        return true
    }

    private func enter(_ entry: FTSENT, level: Int, goesOn: () -> Bool) -> Bool {
        let path = String(cString: entry.fts_path)
        if level > 0 {
            let name = entry.name
            if name == ".git" { return false }
            if isDependencyFolder(path, named: name) {
                measure(path, goesOn: goesOn)
                return false
            }
            if level >= Self.deepest { return false }
        }
        open.append(Folder(path: path, hasGit: isThere("\(path)/.git")))
        return true
    }

    /// `dist` and `build` are none: they may be the operator's own work (D1).
    private func isDependencyFolder(_ path: String, named name: String) -> Bool {
        let beside = open.last?.path ?? ""
        return switch name {
        case "node_modules": true
        case ".venv", "venv": isThere("\(path)/pyvenv.cfg")
        case ".build": isThere("\(beside)/Package.swift")
        case "target": isThere("\(beside)/Cargo.toml")
        case ".next": isThere("\(beside)/package.json")
        default: false
        }
    }

    private func isThere(_ path: String) -> Bool {
        var status = stat()
        return lstat(path, &status) == 0
    }

    /// Adds a dependency folder to its project: the nearest folder above it that holds `.git`, and where there is none,
    /// the first below the code folder, or the code folder itself for one that lies directly in it (D4).
    private func measure(_ path: String, goesOn: () -> Bool) {
        let project = open.lastIndex(where: \.hasGit) ?? min(1, open.count - 1)
        switch open[project].tally.add(path, goesOn: goesOn) {
        case .done: open[project].dependencyFolders += 1
        case .stopped, .cutOff: isCutShort = true
        // One that cannot be opened has added nothing, and is passed over.
        case .notFound, .notAllowed: break
        }
    }

    private func touch(_ seconds: Int?) {
        guard let seconds, let last = open.indices.last else { return }
        open[last].touched = max(open[last].touched ?? seconds, seconds)
    }

    private func leave() {
        let folder = open.removeLast()
        if folder.dependencyFolders > 0 {
            let now = Date()
            let touched = folder.touched.map {
                min(Date(timeIntervalSince1970: TimeInterval($0)), now)
            }
            found.append(
                DependencyProject(
                    path: folder.path, folders: folder.dependencyFolders,
                    bytes: folder.tally.use(asOf: now).bytes, lastTouched: touched))
        }
        // What is in a project is a touch of the folder around it, too: of a submodule, say.
        touch(folder.touched)
    }
}
