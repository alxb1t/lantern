import Foundation

/// A Mac to read: a reader for each kind of value. A test makes one that is pretended.
public struct Mac: Sendable {
    /// The id of the user who asks.
    public let user: UInt32
    public let load: any Reader<Load>
    public let processes: any Reader<[RunningProcess]>

    public init(user: UInt32, load: any Reader<Load>, processes: any Reader<[RunningProcess]>) {
        self.user = user
        self.load = load
        self.processes = processes
    }

    /// The Mac this runs on.
    public static var real: Mac {
        let tools = SystemToolRunner()
        return Mac(
            user: getuid(), load: SystemLoadReader(), processes: PsProcessReader(tools: tools))
    }
}
