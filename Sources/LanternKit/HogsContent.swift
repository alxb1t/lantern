/// Which of its two lists the Hogs view shows.
public enum HogsList: CaseIterable, Sendable {
    case processes, services

    public var name: String {
        switch self {
        case .processes: "Processes"
        case .services: "Services"
        }
    }
}

/// The time over which the processes are ranked.
public enum HogsPeriod: CaseIterable, Sendable {
    case day, week

    public var name: String {
        switch self {
        case .day: "24 hours"
        case .week: "7 days"
        }
    }
}

/// What the Hogs view says, and none of how it looks: `docs/design/SPEC.md`, section 5.2.
public struct HogsContent: Equatable, Sendable {
    /// What is chosen on the two switches in the header.
    public let list: HogsList
    public let period: HogsPeriod

    public init(list: HogsList = .processes, period: HogsPeriod = .day) {
        self.list = list
        self.period = period
    }
}
