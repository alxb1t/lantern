import Foundation

// The words of the notifications: `docs/design/SPEC.md`, section 6, with the figures of the moment.

extension Notice {
    /// `stretch` is the time for which the load has been above the limit of the overload, up to now.
    public init(overload load: Load, lasted: Duration, heaviest: ProcessUse?, stretch: DateInterval)
    {
        let first = "Load \(Load.words(for: load.oneMinute)) on \(load.cores) cores."
        let second = heaviest.map { " Heaviest: \($0.name.shortName), \($0.cpuInWords) CPU." } ?? ""
        self.init(
            kind: .overload, title: "Overloaded for \(Int(lasted / .seconds(60))) minutes",
            text: first + second, target: .peak(stretch))
    }

    public init(_ warning: HealthWarning, of health: Health) {
        let (title, text) = Self.words(warning, of: health)
        self.init(kind: .health(warning), title: title, text: text, target: .health)
    }

    private static func words(_ warning: HealthWarning, of health: Health) -> (String, String) {
        switch warning {
        case .battery:
            let battery = health.battery?.value
            let cycles = battery?.cycles ?? 0
            return (
                "Battery: service recommended",
                "Maximum capacity \(battery?.capacityPercent ?? 0)% of the design, after "
                    + "\(cycles) \(cycles == 1 ? "cycle" : "cycles")."
            )
        case .selfTest:
            return ("SSD: self-test failing", "The self-test no longer reads Verified.")
        case .wear:
            let used = health.drive?.value.log?.percentageUsed ?? 0
            return ("SSD: wear \(used)%", "The drive has reached its rated wear.")
        case .heat: return ("Heat: critical", "macOS is slowing this Mac down.")
        case .memory:
            let swap = health.memory?.value.memory.flatMap { memory in
                memory.swapUsedBytes > 0
                    ? "Swap in use \(BytesInWords.inMemory(memory.swapUsedBytes)) of "
                        + "\(BytesInWords.inMemory(memory.swapBytes))."
                    : nil
            }
            return ("Memory: pressure critical", swap ?? "macOS has little memory left.")
        }
    }
}
