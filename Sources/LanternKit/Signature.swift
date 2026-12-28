/// Who signed a program, by the signature that it carries. What Swift or Go builds on a Mac has a signature that
/// names no team, and a script has none at all.
public struct Signature: Equatable, Sendable {
    /// The team of the developer. Nothing when the signature names none, or there is no signature.
    public let team: String?
    /// Whether there is a file. One that is not there has no signature, and that may be for a moment.
    public let isThere: Bool

    public init(team: String?, isThere: Bool = true) {
        self.team = team
        self.isThere = isThere
    }
}

/// The signature of one file. Who needs it takes this interface, never the real form.
///
/// A reading blocks its thread until the Mac answers. It gives nothing for a file that is there and cannot be read.
public protocol SignatureReader: Sendable {
    func read(_ path: String) -> Reading<Signature>
}
