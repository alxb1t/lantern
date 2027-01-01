import Foundation
import LanternKit

/// What an app told a macOS that does not hear it.
@MainActor
public final class PretendActivities: AppActivities {
    private final class Begun: NSObject {
        let activity: AppActivity
        init(_ activity: AppActivity) { self.activity = activity }
    }

    private var begun: [Begun] = []
    /// What was asked of it, in order, such as `begin user`.
    public private(set) var asked: [String] = []
    /// Those that go on.
    public var going: [AppActivity] { begun.map(\.activity) }

    public init() {}

    public func begin(_ activity: AppActivity) -> any NSObjectProtocol {
        let new = Begun(activity)
        begun.append(new)
        asked.append("begin \(activity)")
        return new
    }

    public func end(_ token: any NSObjectProtocol) {
        guard let ended = token as? Begun else { return }
        begun.removeAll { $0 === ended }
        asked.append("end \(ended.activity)")
    }
}
