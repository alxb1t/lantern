/// What the Mac runs on now.
public struct Power: Equatable, Sendable {
    /// True for a Mac without a battery too.
    package let isOnMains: Bool
    /// How full the battery is, in percent. Nothing when the Mac has none.
    package let charge: Int?

    public init(isOnMains: Bool, charge: Int?) {
        self.isOnMains = isOnMains
        self.charge = charge
    }
}

/// What gives the Mac its power, as the dictionaries that the system describes each source with.
public protocol PowerSources: Sendable {
    /// Without a battery there is none in the list. Nothing when the system does not answer.
    func descriptions() -> [[String: Any]]?
}

/// Whether the Mac is on mains, and the charge. It costs next to nothing, unlike the battery's health.
public struct PowerReader: Reader {
    private let sources: any PowerSources

    public init(sources: any PowerSources) {
        self.sources = sources
    }

    public func read() -> Reading<Power> {
        Reading(sources.descriptions().map(Power.init), how: "IOPSCopyPowerSourcesInfo")
    }
}

extension Power {
    /// Reads the names and the words that `IOPSKeys.h` lists.
    fileprivate init(_ sources: [[String: Any]]) {
        let battery = sources.first {
            $0["Type"] as? String == "InternalBattery" && $0["Is Present"] as? Bool != false
        }
        var charge: Int?
        if let now = battery?["Current Capacity"] as? Int,
            let full = battery?["Max Capacity"] as? Int, full > 0
        {
            charge = now * 100 / full
        }
        self.init(
            isOnMains: battery?["Power Source State"] as? String != "Battery Power", charge: charge)
    }
}
