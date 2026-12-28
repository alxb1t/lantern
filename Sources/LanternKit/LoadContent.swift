import Foundation

/// What the Load view says, and none of how it looks: `docs/design/SPEC.md`, section 5.1.
public struct LoadContent: Equatable, Sendable {
    /// Nothing when there is no data: `noData` stands in its place.
    public let figure: Figure?
    public let chart: DayChart
    /// The list of the processes that use the CPU now, the heaviest first.
    public let rows: [Row]
    /// Such as `CPU, 24 h`, or the span that exists: `CPU, 48 min`.
    public let cpuOfDayTitle: String

    public static let noData = "reading"
    public static let nowTitle = "Using the CPU now"
    public static let appTitle = "App"
    public static let cpuTitle = "CPU"
    public static let memoryTitle = "Memory"

    /// Rows of less are left out, and no more than so many are shown.
    static let leastCores = 0.01
    static let mostRows = 15

    public struct Figure: Equatable, Sendable {
        public let number: String
        public let level: String
        /// That of an overloaded Mac.
        public let mark: Status?
        public let words: String
    }

    public struct Row: Equatable, Sendable {
        public let name: String
        /// Empty when it is not known.
        public let app: String
        public let cpu: String
        public let cpuOfDay: String
        public let memory: String
    }

    public init(_ day: LoadDay, _ now: Now?, clock: ClockStyle = .system) {
        figure = now.map { now in
            let level = now.load.level
            return Figure(
                number: DayChart.words(forLoad: now.load.oneMinute),
                level: level == .overloaded ? "overloaded" : level == .busy ? "busy" : "calm",
                mark: level == .overloaded ? level.status : nil,
                words: "load now, against \(now.load.cores) cores")
        }
        chart = DayChart(day, clock: clock)
        rows = (now?.processes ?? []).filter { $0.cores >= Self.leastCores }
            .prefix(Self.mostRows)
            .map { use in
                Row(
                    name: use.name, app: use.app ?? "",
                    cpu: "\(Int((use.cores * 100).rounded()))%",
                    cpuOfDay: Self.words(forCPUTime: day.cpuTimes[use.name] ?? .zero),
                    memory: BytesInWords.inMemory(use.residentBytes))
            }
        cpuOfDayTitle = "CPU, " + Self.words(forSpan: day)
    }

    /// `38 min`, `1 h 02 min`, and `< 1 min` below one.
    static func words(forCPUTime time: Duration) -> String {
        let minutes = Int(time / .seconds(60))
        if minutes < 1 { return "< 1 min" }
        if minutes < 60 { return "\(minutes) min" }
        let rest = minutes % 60
        return "\(minutes / 60) h \(rest < 10 ? "0" : "")\(rest) min"
    }

    /// How much of the last day there is a history of. Without one the day is named.
    private static func words(forSpan day: LoadDay) -> String {
        guard let began = day.historyBegan else { return "24 h" }
        let seconds = day.end.timeIntervalSince(began)
        if seconds >= LoadDay.length { return "24 h" }
        return seconds >= 3_600
            ? "\(Int(seconds / 3_600)) h" : "\(max(1, Int(seconds / 60))) min"
    }
}
