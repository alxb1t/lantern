/// The folders in the home folder that are known to fill up (plan 05, D13). They stand in the order in which the first
/// scan reads them.
public enum KnownPlace: String, Codable, CodingKeyRepresentable, CaseIterable, Sendable {
    case toolCaches, appCaches, docker, ollamaModels, downloads, npmCache, goModules

    package var name: String {
        switch self {
        case .toolCaches: "Tool caches"
        case .appCaches: "App caches"
        case .docker: "Docker"
        case .ollamaModels: "Ollama models"
        case .downloads: "Downloads"
        case .npmCache: "npm cache"
        case .goModules: "Go modules"
        }
    }

    /// The name in the disk bar, where there is little room.
    public var shortName: String { self == .ollamaModels ? "Ollama" : name }

    /// The path from the home folder on.
    public var folder: String {
        switch self {
        case .toolCaches: ".cache"
        case .appCaches: "Library/Caches"
        case .docker: "Library/Containers/com.docker.docker"
        case .ollamaModels: ".ollama/models"
        case .downloads: "Downloads"
        case .npmCache: ".npm"
        case .goModules: "go/pkg/mod"
        }
    }

    package func path(in home: String) -> String { "\(home)/\(folder)" }
}

extension KnownPlace {
    /// The places as Disk lists them: by size and then by name; then an empty one, one without a size, as one that is
    /// not found, one that is not allowed. While a scan runs nothing changes its place, but for one that is refused. A
    /// scan reads the places in this order, too; the first one in the order of `KnownPlace`.
    static func order(last: DiskScan?, progress: ScanProgress?) -> [KnownPlace] {
        var order = KnownPlace.allCases
        if let last {
            func rank(_ place: KnownPlace) -> (Int, Int, String) {
                switch last.places[place]?.answer {
                case .read(let use):
                    use.bytes > 0 && use.lastUsed != nil
                        ? (0, -use.bytes, place.name) : (1, 0, place.name)
                case nil, .notFound, .notOnThisMac, .notRead: (2, 0, place.name)
                case .notAllowed: (3, 0, place.name)
                }
            }
            order.sort { rank($0) < rank($1) }
        }
        let refused = order.filter {
            (progress?.read[$0] ?? last?.places[$0])?.answer == .notAllowed
        }
        return order.filter { !refused.contains($0) } + refused
    }
}
