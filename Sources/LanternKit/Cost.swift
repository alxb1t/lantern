/// What this process has cost the Mac since it began.
public struct Cost: Equatable, Sendable {
    /// The CPU time of the process itself.
    package let own: Duration
    /// That of the tools it has started, once each has ended.
    package let tools: Duration
    /// The CPU time of the process's main thread alone, which `own` holds too: what is drawn is drawn on it. Nothing
    /// where that is not known.
    package let mainThread: Duration
    /// The memory it holds now, as Activity Monitor shows it.
    package let memoryBytes: Int
    /// The most it has held.
    package let mostMemoryBytes: Int

    package var cpuTime: Duration { own + tools }

    public init(
        own: Duration, tools: Duration, mainThread: Duration = .zero, memoryBytes: Int,
        mostMemoryBytes: Int
    ) {
        self.own = own
        self.tools = tools
        self.mainThread = mainThread
        self.memoryBytes = memoryBytes
        self.mostMemoryBytes = mostMemoryBytes
    }
}
