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

    /// The folder that `LANTERN_FOLDER` names, else `Library/Application Support/Lantern` in the home folder. A path
    /// that is empty or does not begin at the root is a slip, and is never answered with the folder of the app.
    public static func url(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) throws(NoFullPath) -> URL {
        guard let path = environment[variable] else {
            return home.appending(path: "Library/Application Support/\(Lantern.name)")
        }
        guard path.hasPrefix("/") else { throw NoFullPath(path: path) }
        return URL(filePath: path, directoryHint: .isDirectory)
    }

    /// Makes the folder when it is not there, and an empty file in it, both for nobody but the user: they tell what
    /// the user runs, and when.
    static func makeFile(_ name: String, in folder: URL) throws {
        let files = FileManager.default
        try files.createDirectory(
            at: folder, withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        let file = folder.appending(path: name).path(percentEncoded: false)
        if !files.fileExists(atPath: file) {
            guard
                files.createFile(
                    atPath: file, contents: nil, attributes: [.posixPermissions: 0o600])
            else { throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: file]) }
        }
    }
}
