import Foundation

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
    /// Nothing before the first answer of the record. It may still be that of the period before.
    public let processes: Processes?
    /// Nothing unless that list is chosen, and before the first reading of the services.
    public let services: Services?

    public static let appTitle = LoadContent.appTitle
    public static let cpuTimeTitle = "CPU time"
    public static let memoryTitle = LoadContent.memoryTitle

    /// The list of those that used the most CPU time.
    public struct Processes: Equatable, Sendable {
        /// The header of the names, which names the time: `CPU time over the last 24 hours`.
        public let title: String
        /// The header of the charts: `By hour`.
        public let chartTitle: String
        /// What VoiceOver says of the chart of a row.
        public let chartLabel: String
        public let rows: [Row]
        /// Whether the last bar is now.
        public let isLit: Bool
    }

    public struct Row: Equatable, Sendable {
        public let name: String
        /// Empty when it is not known.
        public let app: String
        public let cpuTime: String
        public let memory: String
        /// The CPU time of each stretch as a share of that of the busiest, the oldest first. Nothing where there is no
        /// record.
        public let bars: [Double?]
    }

    public init(
        list: HogsList = .processes, period: HogsPeriod = .day, day: HogsDay? = nil,
        isLit: Bool = false, services: Services? = nil, clock: ClockStyle = .system
    ) {
        self.list = list
        self.period = period
        self.services = list == .services ? services : nil
        processes = day.map { Self.processes($0, isLit: isLit, clock: clock) }
    }

    private static func processes(_ day: HogsDay, isLit: Bool, clock: ClockStyle) -> Processes {
        let time = day.period == .day ? "hour" : "8 hours"
        return Processes(
            title: title(of: day, clock: clock), chartTitle: "By \(time)",
            chartLabel: "CPU use by \(time)", rows: day.processes.map { row($0, day) },
            isLit: isLit)
    }

    private static func row(_ process: HogsDay.Hog, _ day: HogsDay) -> Row {
        let busiest = process.byStretch.max() ?? .zero
        return Row(
            name: process.name, app: process.app ?? "",
            cpuTime: LoadContent.words(forCPUTime: process.cpuTime),
            memory: BytesInWords.inMemory(process.residentBytes),
            bars: zip(day.hasRows, process.byStretch).map { hasRow, cpuTime in
                hasRow ? (busiest > .zero ? cpuTime / busiest : 0) : nil
            })
    }

    /// With less than a day of record the time at which it began stands for both periods, and with less than a week
    /// its day.
    private static func title(of day: HogsDay, clock: ClockStyle) -> String {
        if let began = day.historyBegan {
            let age = day.end.timeIntervalSince(began)
            if age < Double(HogsPeriod.day.seconds) {
                return "CPU time since \(clock.words(for: began))"
            }
            if age < Double(day.period.seconds) {
                return "CPU time since \(clock.dayWords(for: began))"
            }
        }
        return "CPU time over the last \(day.period.name)"
    }
}

extension ClockStyle {
    /// A day, such as `15 Aug`.
    func dayWords(for date: Date) -> String {
        let months = [
            "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
        ]
        let parts = calendar.dateComponents([.month, .day], from: date)
        return "\(parts.day ?? 0) \(months[(parts.month ?? 1) - 1])"
    }
}
