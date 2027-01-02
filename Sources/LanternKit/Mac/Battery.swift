import Foundation

/// The health of the battery, as System Information shows it.
public struct Battery: Codable, Equatable, Sendable {
    /// How often it was used up and charged again.
    package let cycles: Int
    /// What it holds when it is full, in percent of what it was made to hold.
    package let capacityPercent: Int
    /// In macOS's own word, such as `Good`.
    package let condition: String
    /// The cycles that it is made for. Nothing when the Mac does not say.
    public let designCycles: Int?

    public init(cycles: Int, capacityPercent: Int, condition: String, designCycles: Int? = nil) {
        self.cycles = cycles
        self.capacityPercent = capacityPercent
        self.condition = condition
        self.designCycles = designCycles
    }
}

/// What the registry says of the battery, and the tool does not.
public protocol BatteryRegistry: Sendable {
    /// The cycles that the battery is made for. Nothing without a battery, and when the registry does not say.
    func designCycles() -> Int?
}

/// The battery's health, through `system_profiler`: no interface for code gives the system's own figure.
public struct ProfilerBatteryReader: Reader {
    private let tools: any ToolRunner
    private let registry: any BatteryRegistry

    public init(tools: any ToolRunner, registry: any BatteryRegistry) {
        self.tools = tools
        self.registry = registry
    }

    public func read() -> Reading<Battery> {
        let entries: [PowerEntry]? = tools.entries(of: .battery)
        return Reading(
            entries?.lazy.compactMap(\.health).first.flatMap {
                Battery($0, designCycles: registry.designCycles())
            },
            how: SystemTool.ProfilerData.battery.how)
    }
}

/// One entry of `SPPowerDataType`. Only that of a battery has a health.
private struct PowerEntry: Decodable {
    let health: Health?

    enum CodingKeys: String, CodingKey {
        case health = "sppower_battery_health_info"
    }

    struct Health: Decodable {
        let cycles: Int
        /// As it is shown: `80%`.
        let maximumCapacity: String
        let condition: String

        enum CodingKeys: String, CodingKey {
            case cycles = "sppower_battery_cycle_count"
            case maximumCapacity = "sppower_battery_health_maximum_capacity"
            case condition = "sppower_battery_health"
        }
    }
}

extension Battery {
    fileprivate init?(_ health: PowerEntry.Health, designCycles: Int?) {
        guard let percent = Int(health.maximumCapacity.prefix { $0.isNumber }) else { return nil }
        self.init(
            cycles: health.cycles, capacityPercent: percent, condition: health.condition,
            designCycles: designCycles.flatMap { $0 > 0 ? $0 : nil })
    }
}
