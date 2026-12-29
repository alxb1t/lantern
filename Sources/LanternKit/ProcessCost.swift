/// What a process has used since it began, as `proc_pid_rusage` gives it.
public struct ProcessUsage: Equatable, Sendable {
    /// How long ago it began, without the time asleep.
    public let age: Duration
    /// What it has cost in that time. Its tools are all the processes it started, each once it has ended.
    public let cost: Cost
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

    private var limits: AgainstLimits {
        AgainstLimits(
            cpuShare: usage.cost.cpuTime / usage.age, mostMemoryBytes: usage.cost.mostMemoryBytes)
    }

    public var isUnderTheLimits: Bool { limits.isUnder }

    /// The figures and the verdict, in words.
    public var text: String {
        let cost = usage.cost
        return """
            The app ran for \(usage.age.inWords) from its start, without a window, with a record of its own.
            CPU       \((cost.cpuTime / usage.age).ofOneCore): \((cost.own / usage.age).percent) its own, \
            \((cost.tools / usage.age).percent) of the tools it started; the limit is \(Limits.cost.percent)
            memory    \(BytesInWords.inMemory(cost.mostMemoryBytes)) at its highest, \
            \(BytesInWords.inMemory(cost.memoryBytes)) at the end; the limit is \
            \(BytesInWords.inMemory(Limits.memoryBytes))
            measured  all since the process began, the start of the app too, which costs the most: a shorter \
            run is dearer by the minute. No scan of the disk is in it: the first waits for a click.
            \(limits.verdict)
            """
    }
}
