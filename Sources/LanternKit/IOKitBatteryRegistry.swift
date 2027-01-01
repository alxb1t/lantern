import Foundation
import IOKit

/// The battery in the registry, `AppleSmartBattery`. The power sources give a figure for the cycles that it is made for
/// too, and that one is wrong: they say 300 of a battery that is made for 1000.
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
