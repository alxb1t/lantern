/// What a process has used since it began, as `proc_pid_rusage` gives it.
public struct ProcessUsage: Equatable, Sendable {
    /// How long ago it began, without the time asleep.
    public let age: Duration
    /// The CPU time of the process itself.
    public let own: Duration
    /// That of the processes it started, each once it has ended.
    public let children: Duration
    /// The memory it holds now, as Activity Monitor shows it.
    public let memoryBytes: Int
    /// The most it has held.
    public let mostMemoryBytes: Int
}

/// How long a tick of the mach clock is: so many nanoseconds are `numer` over `denom`. It is 125 over 3 on a Mac with
/// an Apple chip, and 1 over 1 on one with an Intel chip.
struct Timebase {
    let numer: UInt32
    let denom: UInt32

    func duration(of ticks: UInt64) -> Duration {
        let product = ticks.multipliedFullWidth(by: UInt64(numer))
        let nanoseconds = UInt64(denom).dividingFullWidth(product).quotient
        return .nanoseconds(Int64(nanoseconds))
    }
}

/// What the finished app cost while it ran by itself, held against the two limits (plan 01, D3): `make cost-app`.
public struct AppCostReport: Sendable {
    let usage: ProcessUsage

    public init(_ usage: ProcessUsage) { self.usage = usage }

    private var share: Double { (usage.own + usage.children) / usage.age }
    private var isCPUOver: Bool { share > Limits.cost }
    private var isMemoryOver: Bool { usage.mostMemoryBytes > Limits.memoryBytes }

    public var isUnderTheLimits: Bool { !isCPUOver && !isMemoryOver }

    /// The figures and the verdict, in words.
    public var text: String {
        """
        The app ran for \(usage.age.inWords) from its start, without a window, with a record of its own.
        CPU       \(share.ofOneCore): \((usage.own / usage.age).percent) its own, \
        \((usage.children / usage.age).percent) of the tools it started; the limit is \(Limits.cost.percent)
        memory    \(BytesInWords.inMemory(usage.mostMemoryBytes)) at its highest, \
        \(BytesInWords.inMemory(usage.memoryBytes)) at the end; the limit is \
        \(BytesInWords.inMemory(Limits.memoryBytes))
        measured  all since the process began, the start of the app too, which costs the most: a shorter \
        run is dearer by the minute. No scan of the disk is in it: the first waits for a click.
        \(verdict)
        """
    }

    private var verdict: String {
        let over = (isCPUOver ? ["of the CPU"] : []) + (isMemoryOver ? ["of the memory"] : [])
        return over.isEmpty
            ? "Under both limits." : "Over the limit " + over.joined(separator: " and ") + "."
    }
}
