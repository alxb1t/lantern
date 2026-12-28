import Foundation

/// The chart of the last 24 hours, but for how it looks: `docs/design/SPEC.md`, sections 5.1 and 10.
public struct DayChart: Equatable, Sendable {
    /// One for each ten minutes, the oldest first.
    public let loads: [Double?]
    /// Whether the last bar is now.
    public let isLit: Bool
    /// Nothing when nothing is known of the Mac: then there is no line of them.
    public let cores: Int?
    /// The oldest first.
    public let peaks: [PeakMark]
    /// The hours of the clock on the axis, the oldest first.
    public let ticks: [Tick]
    /// Only on the day on which the history began: `History starts today at 13:44.`
    public let historyNote: String?
    /// The bar in which the history began.
    public let historyBar: Int?
    /// What VoiceOver says of the chart.
    public let sentence: String
    /// The bars of what is chosen. Nothing without a choice.
    public let chosen: ClosedRange<Int>?
    /// When the first bar begins.
    public let start: Date
    private let clock: ClockStyle

    /// The number over a peak.
    public struct PeakMark: Equatable, Sendable {
        /// The highest of its bars.
        public let bar: Int
        public let load: Double
        public let words: String
        /// From its beginning to its end.
        public let stretch: DateInterval
        public let isChosen: Bool

        public init(bar: Int, load: Double, words: String, stretch: DateInterval, isChosen: Bool) {
            self.bar = bar
            self.load = load
            self.words = words
            self.stretch = stretch
            self.isChosen = isChosen
        }
    }

    public struct Tick: Equatable, Sendable {
        /// From 0, where the chart begins, to 1, where it ends.
        public let place: Double
        public let words: String
    }

    public init(_ day: LoadDay, clock: ClockStyle, choice: LoadChoice? = nil) {
        chosen = choice.flatMap { day.bars(of: $0) }
        start = day.start
        self.clock = clock
        loads = day.loads
        isLit = day.isLit
        cores = day.cores
        let shown = day.peaks.compactMap { peak in
            Self.highestBar(of: peak, in: day).map { (peak, $0) }
        }
        peaks = shown.map { peak, bar in
            PeakMark(
                bar: bar, load: peak.load, words: Self.words(forLoad: peak.load),
                stretch: peak.stretch,
                isChosen: choice.map { $0.isPeak && $0.stretch == peak.stretch } ?? false)
        }
        sentence = Self.sentence(of: shown.map(\.0), clock: clock)
        ticks = Self.ticks(from: day.start, to: day.end, clock: clock)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = clock.timeZone
        let today = day.historyBegan.flatMap {
            calendar.isDate($0, inSameDayAs: day.end) && $0 >= day.start ? $0 : nil
        }
        historyNote = today.map { "History starts today at \(clock.words(for: $0))." }
        historyBar = today.map {
            min(Int($0.timeIntervalSince(day.start) / LoadDay.barLength), LoadDay.barCount - 1)
        }
    }

    /// What stands beside the rule that follows the pointer: the time at which the bar begins, and its load. A bar
    /// without one, asleep or before the history, has the time alone.
    public func pointerWords(ofBar place: Int) -> String {
        let time = clock.words(for: start + Double(place) * LoadDay.barLength)
        guard loads.indices.contains(place), let load = loads[place] else { return time }
        return "\(time), load \(Self.words(forLoad: load))"
    }

    /// A load as every screen writes it.
    static func words(forLoad load: Double) -> String { String(format: "%.1f", load) }

    private static func highestBar(of peak: Peak, in day: LoadDay) -> Int? {
        let first = (peak.stretch.start.timeIntervalSince(day.start) / LoadDay.barLength)
            .rounded(.down)
        let last = max(
            first,
            (peak.stretch.end.timeIntervalSince(day.start) / LoadDay.barLength).rounded(.up) - 1)
        guard last >= 0, first < Double(LoadDay.barCount) else { return nil }
        var highest: (bar: Int, load: Double)?
        for bar in Int(max(first, 0))...Int(min(last, Double(LoadDay.barCount - 1))) {
            if let load = day.loads[bar], load > highest?.load ?? -1 { highest = (bar, load) }
        }
        return highest?.bar
    }

    /// The offsets of all time zones are whole quarters of an hour.
    private static func ticks(from start: Date, to end: Date, clock: ClockStyle) -> [Tick] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = clock.timeZone
        let quarter = 900.0
        let first = (start.timeIntervalSince1970 / quarter).rounded(.up) * quarter
        return stride(from: first, through: end.timeIntervalSince1970, by: quarter).compactMap {
            second in
            let date = Date(timeIntervalSince1970: second)
            let parts = calendar.dateComponents([.hour, .minute], from: date)
            guard let hour = parts.hour, parts.minute == 0, hour % 3 == 0 else { return nil }
            return Tick(
                place: date.timeIntervalSince(start) / end.timeIntervalSince(start),
                words: clock.hourWords(for: date))
        }
    }

    private static func sentence(of peaks: [Peak], clock: ClockStyle) -> String {
        let count = [
            "No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten",
        ]
        let said = peaks.map {
            "\(words(forLoad: $0.load)) at \(clock.words(for: $0.stretch.start))"
        }
        let number = peaks.count < count.count ? count[peaks.count] : "\(peaks.count)"
        let list =
            said.isEmpty
            ? "No peaks."
            : "\(number) \(said.count == 1 ? "peak" : "peaks"): \(said.joined(separator: ", "))."
        return "Load, last 24 hours. \(list)"
    }
}
