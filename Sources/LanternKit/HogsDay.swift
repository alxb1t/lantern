import Foundation

/// What the record says of who used the most CPU time over a day or a week, for the Hogs view.
public struct HogsDay: Equatable, Sendable {
    public let period: HogsPeriod
    /// The last whole minute. The stretches end here.
    public let end: Date
    /// Nothing without a history.
    public let historyBegan: Date?
    /// Whether there is any row in each stretch, the oldest first: an hour of the day, or eight hours of the week.
    public let hasRows: [Bool]
    /// Those with the most CPU time, the most first.
    public let processes: [Process]

    /// The processes of one name.
    public struct Process: Equatable, Sendable {
        public let name: String
        /// That of the most of its CPU time. Nothing when it is not known.
        public let app: String?
        public let cpuTime: Duration
        /// At its highest in any minute.
        public let residentBytes: Int
        /// The CPU time in each stretch, the oldest first.
        public let byStretch: [Duration]

        public init(
            name: String, app: String?, cpuTime: Duration, residentBytes: Int,
            byStretch: [Duration]
        ) {
            self.name = name
            self.app = app
            self.cpuTime = cpuTime
            self.residentBytes = residentBytes
            self.byStretch = byStretch
        }
    }

    static let mostProcesses = 12

    public init(
        period: HogsPeriod, end: Date, historyBegan: Date? = nil, hasRows: [Bool]? = nil,
        processes: [Process] = []
    ) {
        self.period = period
        self.end = end
        self.historyBegan = historyBegan
        self.hasRows = hasRows ?? Array(repeating: false, count: period.stretches)
        self.processes = processes
    }
}

extension HogsPeriod {
    /// How many bars the chart of a row has.
    var stretches: Int {
        switch self {
        case .day: 24
        case .week: 21
        }
    }

    /// The time of one bar, in seconds: an hour, or eight.
    var stretch: Int {
        switch self {
        case .day: 3_600
        case .week: 8 * 3_600
        }
    }

    var seconds: Int { stretches * stretch }
}

extension Engine {
    /// The processes that used the most CPU time over the day or the week up to the last whole minute. It is added up
    /// from the rows, which hold the heaviest of each minute: a small, steady process reads low. A record that cannot
    /// be read is here as one without a history.
    public func hogs(over period: HogsPeriod) -> HogsDay {
        let now = time.now.date.timeIntervalSince1970
        let end = Date(timeIntervalSince1970: (now / 60).rounded(.down) * 60)
        do {
            return try record.hogs(over: period, until: end)
        } catch {
            return HogsDay(period: period, end: end)
        }
    }
}
