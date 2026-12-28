/// What this process has cost the Mac since it began.
public struct Cost: Equatable, Sendable {
    /// The CPU time of the process itself.
    public let own: Duration
    /// That of the tools it has started, once each has ended.
    public let tools: Duration
    /// The memory it holds now, as Activity Monitor shows it.
    public let memoryBytes: Int
    /// The most it has held.
    public let mostMemoryBytes: Int

    public var cpuTime: Duration { own + tools }

    public init(own: Duration, tools: Duration, memoryBytes: Int, mostMemoryBytes: Int) {
        self.own = own
        self.tools = tools
        self.memoryBytes = memoryBytes
        self.mostMemoryBytes = mostMemoryBytes
    }
}
