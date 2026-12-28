/// The folders in the home folder that are known to fill up (plan 05, D13). They stand in the order in which the first
/// scan reads them.
public enum KnownPlace: String, Codable, CodingKeyRepresentable, CaseIterable, Sendable {
    case toolCaches, appCaches, docker, ollamaModels, downloads, npmCache, goModules

    public var name: String {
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

    public func path(in home: String) -> String { "\(home)/\(folder)" }
}
