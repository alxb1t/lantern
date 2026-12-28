import LanternKit

/// Gives the programs that a test names the team that it says. Each other file has a signature that names none.
public struct PretendSignatureReader: SignatureReader {
    private let team: @Sendable (String) -> String?

    /// The team of each signed program, by its path.
    public init(_ teams: [String: String] = [:]) {
        self.init { teams[$0] }
    }

    /// Asks at each reading.
    public init(_ team: @escaping @Sendable (String) -> String?) {
        self.team = team
    }

    public func read(_ path: String) -> Reading<Signature> {
        Reading(Signature(team: team(path)), how: "pretended")
    }
}
