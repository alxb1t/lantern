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
    /// Nothing without a choice.
    public let selection: Selection?

    public static let thenTitle = "Using the CPU then"
    public static let clearTitle = "Clear"
    static let asleep = "The Mac was asleep."
    static let noRecord = "No record for this time."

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

    /// The line of a choice and the list under it.
    public struct Selection: Equatable, Sendable {
        /// The time: `Peak, 10:41 to 10:57`.
        public let title: String
        /// Such as `16 min, up to 189`, `load 2.4` or `The Mac was asleep.`
        public let detail: String
        /// That of a peak: its mark and the word stand in the line.
        public let isOverloaded: Bool
        /// What used the CPU then, the heaviest first. Nothing where there is no list: asleep, before the history, and
        /// before the first answer.
        public let rows: [Row]?
        public let hasPrevious: Bool
        public let hasNext: Bool

        public static let overloaded = LoadLevel.overloaded.words

        /// The whole line, for VoiceOver.
        public var words: String {
            [title, detail, isOverloaded ? Self.overloaded : ""].filter { !$0.isEmpty }
                .joined(separator: ", ")
        }
    }

    public struct Row: Equatable, Sendable {
        public let name: String
        /// Empty when it is not known.
        public let app: String
        public let cpu: String
        public let cpuOfDay: String
        public let memory: String

        /// What the pointer shows on the name, which a row may cut: all of it.
        public var tooltip: String { name }
    }

    /// `seen` is the load that the chart showed for the choice when it was made: that of the last bar has the load
    /// then in it, which may stand in no row. It counts no longer once that bar has moved on.
    public init(
        _ day: LoadDay, _ now: Now?, clock: ClockStyle = .system, choice: LoadChoice? = nil,
        answer: LoadAnswer? = nil, seen: Double? = nil
    ) {
        figure = now.map { now in
            let level = now.load.level
            return Figure(
                number: Load.words(for: now.load.oneMinute),
                level: level.words,
                mark: level.isOverloaded ? level.status : nil,
                words: "load now, against \(now.load.cores) cores")
        }
        chart = DayChart(day, clock: clock, choice: choice)
        rows = Self.rows(now?.processes ?? [], day)
        selection = choice.map { Self.selection($0, answer, seen, day, clock: clock) }
        cpuOfDayTitle = "CPU, " + Self.words(forSpan: day)
    }

    private static func rows(_ processes: [ProcessUse], _ day: LoadDay) -> [Row] {
        processes.filter { $0.cores >= leastCores }
            .prefix(mostRows)
            .map { use in
                Row(
                    name: use.name, app: use.app ?? "",
                    cpu: use.cpuInWords,
                    cpuOfDay: words(forCPUTime: day.cpuTimes[use.name] ?? .zero),
                    memory: BytesInWords.inMemory(use.residentBytes))
            }
    }

    /// The load is never read from the chart of this day, whose bars have moved on. What was seen at the choice counts,
    /// beside what the rows of its stretch say, while these ten minutes are still the last bar, and until its own answer
    /// is there. After that its answer alone says the load, or why there is none. The answer may still be that of the
    /// choice before: its list stays until the new one is there.
    private static func selection(
        _ choice: LoadChoice, _ answer: LoadAnswer?, _ seen: Double?, _ day: LoadDay,
        clock: ClockStyle
    ) -> Selection {
        let times =
            "\(clock.words(for: choice.stretch.start)) to \(clock.words(for: choice.stretch.end))"
        let peak = choice.isPeak ? day.peak(of: choice) : nil
        let own = answer?.choice == choice ? answer : nil
        let isSeen = own == nil || choice.stretch.end >= day.end
        let load = [isSeen ? seen : nil, own?.load].compactMap(\.self).max()
        let silence = choice.isPeak || load != nil ? nil : answer?.silence

        var detail = load.map { "load " + Load.words(for: $0) } ?? ""
        if let peak {
            // By the minutes that the title names.
            let minutes =
                (choice.stretch.end.timeIntervalSince1970 / 60).rounded(.down)
                - (choice.stretch.start.timeIntervalSince1970 / 60).rounded(.down)
            detail =
                words(forCPUTime: .seconds(minutes * 60))
                + ", up to " + Load.words(for: peak.load)
        }
        if let silence { detail = silence == .asleep ? asleep : noRecord }
        // Without a bar and before its answer nobody knows whether there is anything to list.
        let isUnknown = !choice.isPeak && load == nil && own == nil
        return Selection(
            title: choice.isPeak ? "Peak, \(times)" : times, detail: detail,
            isOverloaded: choice.isPeak,
            rows: silence != nil || isUnknown ? nil : answer.map { rows($0.processes, day) },
            hasPrevious: day.has(.previousPeak, from: choice),
            hasNext: day.has(.nextPeak, from: choice))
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
