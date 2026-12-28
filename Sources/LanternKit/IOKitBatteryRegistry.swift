import Foundation
import IOKit

/// The battery in the registry, `AppleSmartBattery`. The power sources give a figure for its cycles too, and that one
/// is wrong (`docs/sources.md`).
public struct IOKitBatteryRegistry: BatteryRegistry {
    public init() {}

    public func designCycles() -> Int? {
        let battery = IOServiceGetMatchingService(
            kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard battery != 0 else { return nil }
        defer { IOObjectRelease(battery) }
        let property = IORegistryEntryCreateCFProperty(
            battery, "DesignCycleCount9C" as CFString, kCFAllocatorDefault, 0)
        return property?.takeRetainedValue() as? Int
    }
}
