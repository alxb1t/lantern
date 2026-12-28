import LanternKit

/// A process of the pretend Mac that uses the CPU evenly: how much it has used follows from the time.
public struct PretendProgram: Sendable {
    public let id: Int32
    public let parent: Int32
    public let path: String
    /// The CPU it uses, in cores: 0.5 is half of one.
    public let cores: Double
    public let residentBytes: Int
    /// The CPU time it had used when the pretend time began.
    public let before: Duration
    /// When it is there, by `Moment.elapsed`.
    public let life: Range<Duration>

    public init(
        id: Int32, parent: Int32 = 1, path: String, cores: Double, residentBytes: Int = 1_048_576,
        before: Duration = .zero, life: Range<Duration> = .zero ..< .seconds(1_000_000_000)
    ) {
        self.id = id
        self.parent = parent
        self.path = path
        self.cores = cores
        self.residentBytes = residentBytes
        self.before = before
        self.life = life
    }
}

extension Sequence<PretendProgram> {
    /// The processes, as `ps` would give them at this time.
    public func running(at time: Duration) -> [RunningProcess] {
        filter { $0.life.contains(time) }.map {
            RunningProcess(
                id: $0.id, parent: $0.parent, user: Mac.pretendUser,
                residentBytes: $0.residentBytes,
                cpuTime: $0.before + (time - $0.life.lowerBound) * $0.cores, path: $0.path)
        }
    }
}
