import Foundation

/// The one folder that Lantern writes in.
public enum DataFolder {
    /// What the environment calls another folder by. A session and a trial of the app give one of their own.
    public static let variable = "LANTERN_FOLDER"

    public struct NoFullPath: Error, CustomStringConvertible {
        let path: String
        public var description: String {
            "\(variable) is to be the full path of a folder, and it is \"\(path)\""
        }
    }

    public struct NotItsOwn: Error, CustomStringConvertible {
        let path: String
        public var description: String {
            "\(variable) names \"\(path)\", which holds other files and no \(Record.fileName): "
                + "give a folder that is empty, or not there yet, or that holds a record of \(Lantern.name)"
        }
    }

    /// The folder that `LANTERN_FOLDER` names, else `Library/Application Support/Lantern` in the home folder. A path
    /// that is empty or does not begin at the root is a slip, and is never answered with the folder of the app.
    /// A folder that the environment names, and that holds somebody else's files, is refused: nothing is written there.
    public static func url(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) throws -> URL {
        guard let path = environment[variable] else {
            return home.appending(path: "Library/Application Support/\(Lantern.name)")
        }
        guard path.hasPrefix("/") else { throw NoFullPath(path: path) }
        let folder = URL(filePath: path, directoryHint: .isDirectory)
        guard try !isSomebodyElses(folder) else { throw NotItsOwn(path: path) }
        return folder
    }

    /// The name of the file by which a running app is known, in its folder (plan 11, D7).
    static let lockName = "lock"

    /// Whether the folder is there with files in it and no record. An empty `lock` alone is no file of somebody else's:
    /// a start that was stopped before it made the record leaves it.
    private static func isSomebodyElses(_ folder: URL) throws -> Bool {
        let files = FileManager.default
        let path = folder.path(percentEncoded: false)
        guard files.fileExists(atPath: path) else { return false }
        let names = try files.contentsOfDirectory(atPath: path)
        if names.isEmpty || names.contains(Record.fileName) { return false }
        guard names == [lockName] else { return true }
        let lock = try files.attributesOfItem(
            atPath: folder.appending(path: lockName).path(percentEncoded: false))
        return lock[.type] as? FileAttributeType != .typeRegular || lock[.size] as? Int != 0
    }

    /// Makes the folder when it is not there, for nobody but the user.
    static func make(_ folder: URL) throws {
        try FileManager.default.createDirectory(
            at: folder, withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
    }

    /// Makes the folder when it is not there, and an empty file in it, both for nobody but the user: they tell what
    /// the user runs, and when.
    static func makeFile(_ name: String, in folder: URL) throws {
        let files = FileManager.default
        try make(folder)
        let file = folder.appending(path: name).path(percentEncoded: false)
        if !files.fileExists(atPath: file) {
            guard
                files.createFile(
                    atPath: file, contents: nil, attributes: [.posixPermissions: 0o600])
            else { throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: file]) }
        }
    }
}
