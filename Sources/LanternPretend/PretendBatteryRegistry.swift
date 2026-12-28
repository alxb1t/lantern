import LanternKit

/// A registry with what a test gives it of the battery.
public struct PretendBatteryRegistry: BatteryRegistry {
    private let cycles: Int?

    public init(designCycles: Int? = nil) {
        cycles = designCycles
    }

    public func designCycles() -> Int? { cycles }
}
