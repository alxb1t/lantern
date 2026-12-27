import Foundation
import IOKit.ps

/// The power sources, from IOKit.
public struct IOKitPowerSources: PowerSources {
    public init() {}

    public func descriptions() -> [[String: Any]]? {
        guard let state = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let sources = IOPSCopyPowerSourcesList(state)?.takeRetainedValue() as [AnyObject]?
        else { return nil }
        // A source that has gone since has no description.
        return sources.compactMap {
            IOPSGetPowerSourceDescription(state, $0)?.takeUnretainedValue() as? [String: Any]
        }
    }
}
