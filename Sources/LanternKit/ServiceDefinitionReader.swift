import Foundation

/// The file that defines one service. Who needs it takes this interface, never the real form.
///
/// A reading blocks its thread until the Mac answers.
public protocol ServiceDefinitionReader: Sendable {
    func read(_ path: String) -> Reading<ServiceDefinition>
}

/// A definition file, read as a property list. It only reads.
public struct PlistDefinitionReader: ServiceDefinitionReader {
    public init() {}

    public func read(_ path: String) -> Reading<ServiceDefinition> {
        let keys = (try? Data(contentsOf: URL(filePath: path))).flatMap {
            try? PropertyListSerialization.propertyList(from: $0, format: nil) as? [String: Any]
        }
        return Reading(keys.map(ServiceDefinition.init(keys:)), how: "PropertyListSerialization")
    }
}
