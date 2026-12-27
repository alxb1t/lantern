import Foundation
import IOKit.ps

/// The power sources, from IOKit.
public struct IOKitPowerSources: PowerSources {
    public init() {}

    public func descriptions() -> [[String: Any]]? {
        usleep(500_000)
        guard let state = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let sources = IOPSCopyPowerSourcesList(state)?.takeRetainedValue()
        else { return nil }
        // A source that has gone since has no description.
        return (sources as [AnyObject]).compactMap {
            IOPSGetPowerSourceDescription(state, $0)?.takeUnretainedValue() as? [String: Any]
        }
    }
}
