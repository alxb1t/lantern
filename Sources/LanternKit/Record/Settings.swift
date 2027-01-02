import Foundation
import Synchronization

/// What the user can set (plan 07).
///
/// The name of a property is the name of its entry in the file: one that is renamed loses what the file holds of it
/// (plan 16, D8). A new one stands here, and in the line that reads it.
public struct Settings: Equatable, Sendable, Encodable {
    /// Whether macOS starts Lantern when the user logs in.
    public var startsAtLogin = true
    /// Whether the app follows macOS, or holds light or dark.
    public var appearance = Appearance.auto
    /// The two kinds of notifications.
    public var tellsOfOverload = true
    public var tellsOfHealth = true
    /// The folders in which projects are looked for, as full paths. Nothing until they were looked for.
    public var codeFolders: [String]?

    public init() {}

    /// The folders in the home folder that usually hold code (plan 05, D2).
    static let usualCodeFolders = ["Developer", "Code", "Projects", "src"]
}

/// Keeps the settings, in a small file in the data folder (plan 07, D3). There is one for the life of the app, which the
/// engine and the screens share.
///
/// An entry that this Lantern does not know is kept when the file is written, and a file that cannot be read counts as
/// none.
public final class SettingsStore: Sendable {
    static let fileName = "settings.json"

    private let folder: URL?
    private let settings: Mutex<Settings>

    /// Without a folder nothing is kept: the settings are those of a first start, and no change can be saved.
    public init(folder: URL?) {
        self.folder = folder
        settings = Mutex(folder.map { Settings(Self.entries(in: $0)) } ?? Settings())
    }

    public var now: Settings { settings.withLock(\.self) }

    /// Why a change cannot be saved where there is no folder.
    public struct NoFolder: Error {}

    /// Changes them, at once. One that cannot be written is no change: they stay as the file holds them, and this
    /// throws the reason (plan 12, D15).
    public func change(_ change: (inout Settings) -> Void) throws {
        try settings.withLock { settings in
            var new = settings
            change(&new)
            guard new != settings else { return }
            guard let folder else { throw NoFolder() }
            try Self.write(new, in: folder)
            settings = new
        }
    }

    /// Takes the code folders that were looked for (plan 05, D2). They are no change of the user's: they hold also when
    /// they cannot be written, and then this throws the reason.
    func keepFound(codeFolders: [String]) throws {
        try settings.withLock { settings in
            settings.codeFolders = codeFolders
            if let folder { try Self.write(settings, in: folder) }
        }
    }

    /// The file is the old one or the whole new one.
    private static func write(_ settings: Settings, in folder: URL) throws {
        var entries = entries(in: folder)
        // Every entry of a setting goes before the new ones come: a setting that holds nothing has none.
        for case (let name?, _) in Mirror(reflecting: settings).children { entries[name] = nil }
        let set = try JSONSerialization.jsonObject(with: JSONEncoder().encode(settings))
        entries.merge(set as? [String: Any] ?? [:]) { _, new in new }
        try DataFolder.makeFile(fileName, in: folder)
        try JSONSerialization.data(withJSONObject: entries, options: [.prettyPrinted, .sortedKeys])
            .write(to: folder.appending(path: fileName), options: .atomic)
    }

    private static func entries(in folder: URL) -> [String: Any] {
        let data = try? Data(contentsOf: folder.appending(path: fileName))
        return data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
    }
}

extension Settings {
    /// An entry that is missing, or no such value, is as at a first start.
    fileprivate init(_ entries: [String: Any]) {
        func entry(_ name: CodingKeys) -> Any? { entries[name.stringValue] }
        startsAtLogin = entry(.startsAtLogin) as? Bool ?? startsAtLogin
        appearance = (entry(.appearance) as? String).flatMap(Appearance.init) ?? appearance
        tellsOfOverload = entry(.tellsOfOverload) as? Bool ?? tellsOfOverload
        tellsOfHealth = entry(.tellsOfHealth) as? Bool ?? tellsOfHealth
        codeFolders = entry(.codeFolders) as? [String]
    }
}
