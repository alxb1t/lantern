import LanternKit

/// Power sources that a test makes up. Nothing means that the system does not answer.
public struct PretendPowerSources: PowerSources {
    private let sources: [[String: any Sendable]]?

    public init(_ sources: [[String: any Sendable]]?) {
        self.sources = sources
    }

    public func descriptions() -> [[String: Any]]? {
        sources
    }
}
