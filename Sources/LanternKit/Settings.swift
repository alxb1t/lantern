import Foundation

/// What the user can set, in a small file in the data folder (plan 07, D3). An entry that this Lantern does not know is
/// kept when the file is written, and a file that cannot be read counts as none.
enum Settings {
    static let fileName = "settings.json"
    private static let codeFoldersName = "codeFolders"

    /// The folders in the home folder that usually hold code (plan 05, D2).
    static let usualCodeFolders = ["Developer", "Code", "Projects", "src"]

    /// The folders in which projects are looked for, as full paths. Nothing when the file does not say.
    static func codeFolders(in folder: URL) -> [String]? {
        entries(in: folder)[codeFoldersName] as? [String]
    }

    /// Writes them. The file is the old one or the whole new one.
    static func keep(codeFolders: [String], in folder: URL) throws {
        var entries = entries(in: folder)
        entries[codeFoldersName] = codeFolders
        try DataFolder.makeFile(fileName, in: folder)
        try JSONSerialization.data(withJSONObject: entries, options: [.prettyPrinted, .sortedKeys])
            .write(to: folder.appending(path: fileName), options: .atomic)
    }

    private static func entries(in folder: URL) -> [String: Any] {
        let data = try? Data(contentsOf: folder.appending(path: fileName))
        return data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
    }
}
