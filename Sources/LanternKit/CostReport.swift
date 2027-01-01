import Foundation

/// How much there is in the record.
struct RecordSize {
    let bytes: Int
    let rows: Int
    /// Those since the first reading of the services, which found all of them.
    let serviceChanges: Int
}

/// What the engine cost while it ran by itself, held against the two limits (plan 01, D3): `make cost`.
public struct CostReport: Sendable {
    /// What was read meanwhile.
    struct Readings {
        /// The load over one minute, at each reading.
        var loads: [Double] = []
        var cores = 0
        /// How often the Mac was found on mains, and on battery.
        var onMains = 0
        var onBattery = 0
        var processes = 0
        var services = 0
        var health = 0
    }

    /// How long it ran, without the time asleep.
    let time: Duration
    /// The CPU time of that run, and the memory of the whole process.
    let cost: Cost
    let givesWay: GivingWay?
    let readings: Readings
    let recordAtFirst: RecordSize
    let record: RecordSize

    /// What a change of a service takes in the record: a pretend month with ten changes a minute took about so many
    /// bytes more for each.
    private static let bytesOfAChange = 15

    private var limits: AgainstLimits {
        AgainstLimits(cpuShare: cost.cpuTime / time, mostMemoryBytes: cost.mostMemoryBytes)
    }

    public var isUnderTheLimits: Bool { limits.isUnder }

    /// The figures and the verdict, in words.
    public var text: String {
        let cost = cost
        return """
            The engine ran by itself for \(time.inWords).
            CPU       \((cost.cpuTime / time).ofOneCore): \((cost.own / time).percent) its own, \
            \((cost.tools / time).percent) of its tools; the limit is \(Limits.cost.percent)
            memory    \(BytesInWords.inMemory(cost.mostMemoryBytes)) at its highest; \
            the limit is \(BytesInWords.inMemory(Limits.memoryBytes))
            gave way  \(whatGaveWay)
            load      \(readings.load)
            readings  load \(readings.loads.count), processes \(readings.processes), \
            services \(readings.services), health \(readings.health)
            record    \(growth)
            \(limits.verdict)
            """
    }

    private var whatGaveWay: String {
        if let givesWay { return givesWay.words }
        return time < Limits.costIsKnown
            ? "nothing: the engine looks at its cost from \(Limits.costIsKnown.inWords) on"
            : "nothing"
    }

    private var growth: String {
        let changes = Double(record.serviceChanges) * (Limits.rowsAreKept / time)
        return
            "\(BytesInWords.onDisk(record.bytes - recordAtFirst.bytes)) more, with \(record.rows) rows and "
            + "\(record.serviceChanges) changes of services: at that rate \(Int(changes.rounded())) in "
            + "\(Int(Limits.rowsAreKept / .seconds(86_400))) days, about "
            + BytesInWords.onDisk(Int(changes) * Self.bytesOfAChange)
    }
}

/// What something has cost, held against the two limits (plan 01, D3). With a window open only the memory is judged, by
/// a limit of its own (plan 12, D16).
struct AgainstLimits {
    /// Of one core.
    let cpuShare: Double
    let mostMemoryBytes: Int
    var hasWindow = false

    var memoryLimit: Int { hasWindow ? Limits.memoryWithAWindowBytes : Limits.memoryBytes }
    private var isCPUOver: Bool { !hasWindow && cpuShare > Limits.cost }
    private var isMemoryOver: Bool { mostMemoryBytes > memoryLimit }

    var isUnder: Bool { !isCPUOver && !isMemoryOver }

    var verdict: String {
        let over = (isCPUOver ? ["of the CPU"] : []) + (isMemoryOver ? ["of the memory"] : [])
        guard over.isEmpty else { return "Over the limit " + over.joined(separator: " and ") + "." }
        return hasWindow ? "Under the limit of the memory." : "Under both limits."
    }
}

extension CostReport.Readings {
    fileprivate var load: String {
        guard let lowest = loads.min(), let highest = loads.max() else { return "not read" }
        let average = loads.reduce(0, +) / Double(loads.count)
        let power = (onMains > 0 ? ["on mains"] : []) + (onBattery > 0 ? ["on battery"] : [])
        return String(format: "%.2f to %.2f on ", lowest, highest) + "\(cores) cores, "
            + String(format: "%.2f on average", average)
            + (power.isEmpty ? "" : ", " + power.joined(separator: " and "))
    }
}
