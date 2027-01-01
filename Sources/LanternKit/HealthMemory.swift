import Foundation

// What is said of the memory: its state, its name, its words and its warning.

extension MemoryPressure {
    /// That of the memory as a whole: the swap has none (plan 01, D2).
    public var status: Status {
        switch self {
        case .normal: .ok
        case .warning: .watch
        case .critical: .warn
        }
    }
}

extension MemoryUse {
    static let name = "Memory"

    /// The pressure carries the state, so it is told, and not the swap (plan 06, D8).
    var popoverWords: String? { pressure.map { "memory pressure \($0)" } }

    /// Whether it is to be told. Nothing without the pressure.
    var warns: Bool? { pressure.map { $0.status == .warn } }

    /// The title and the text of its notification.
    static func noticeWords(_ use: MemoryUse?) -> (String, String) {
        let swap = use?.memory.flatMap { memory in
            memory.swapUsedBytes > 0
                ? "Swap in use \(BytesInWords.inMemory(memory.swapUsedBytes)) of "
                    + "\(BytesInWords.inMemory(memory.swapBytes))."
                : nil
        }
        return ("Memory: pressure critical", swap ?? "macOS has little memory left.")
    }
}

extension HealthWords {
    /// The pressure leads the row, for it carries the state (plan 06, D2). Without it there may still be the swap.
    init?(_ use: MemoryUse) {
        if use.pressure == nil, use.memory == nil { return nil }
        self.init(
            use.pressure.map { .value("\($0)".capitalized) } ?? .missing("not available"),
            status: use.pressure?.status, unit: "memory pressure",
            line: "Swap: \(use.memory.map(Self.swap) ?? "not available").")
    }

    /// Such as `7.7 of 9 GB in use`: a unit that is that of the second number is not said twice.
    private static func swap(_ memory: Memory) -> String {
        guard memory.swapUsedBytes > 0 else { return "none in use" }
        let used = BytesInWords.inMemory(memory.swapUsedBytes)
        let all = BytesInWords.inMemory(memory.swapBytes)
        let unit = all.drop { $0 != " " }
        return "\(used.hasSuffix(unit) ? String(used.dropLast(unit.count)) : used) of \(all) in use"
    }
}
