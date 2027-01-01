import Foundation

/// The file that defines one service. Who needs it takes this interface, never the real form.
///
/// A reading blocks its thread until the Mac answers.
public protocol ServiceDefinitionReader: Sendable {
    func read(_ path: String) -> Reading<ServiceDefinition>
}

/// A definition file, read as a property list. It only reads. Which file it is, the service chooses: only a plain
/// file is read, and only a small one.
public struct PlistDefinitionReader: ServiceDefinitionReader {
    public init() {}

    public func read(_ path: String) -> Reading<ServiceDefinition> {
        let keys = Self.content(of: path).flatMap {
            try? PropertyListSerialization.propertyList(from: $0, format: nil) as? [String: Any]
        }
        return Reading(keys.map(ServiceDefinition.init(keys:)), how: "PropertyListSerialization")
    }

    /// The bytes of a plain file of no more than `Limits.mostDefinition`. Nothing for anything else.
    private static func content(of path: String) -> Data? {
        // Without `O_NONBLOCK` the opening of a named pipe waits until somebody writes into it.
        let descriptor = open(path, O_RDONLY | O_NONBLOCK)
        guard descriptor >= 0 else { return nil }
        let file = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        // The kind of what was opened: the name may by now be that of something else.
        var status = stat()
        guard fstat(descriptor, &status) == 0, status.st_mode & S_IFMT == S_IFREG else {
            return nil
        }
        // One byte more than may be, to see that there is more. The file may grow while it is read.
        let most = Limits.mostDefinition
        var content = Data()
        while content.count <= most {
            guard let piece = try? file.read(upToCount: most + 1 - content.count), !piece.isEmpty
            else { return content }
            content += piece
        }
        return nil
    }
}
