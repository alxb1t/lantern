import LanternKit

/// Gives each file that a test names its definition. The others cannot be read.
public struct PretendDefinitionReader: ServiceDefinitionReader {
    private let definitions: [String: ServiceDefinition]

    /// By the path of the file.
    public init(_ definitions: [String: ServiceDefinition] = [:]) {
        self.definitions = definitions
    }

    public func read(_ path: String) -> Reading<ServiceDefinition> {
        Reading(definitions[path], how: "pretended")
    }
}
