import Foundation

/// What is chosen on the chart of the Load view: a whole peak, or ten minutes. It is a stretch of time and no number of
/// a bar, for the chart moves on by a minute with each row (`docs/design/SPEC.md`, section 5.1).
public struct LoadChoice: Equatable, Sendable {
    public let stretch: DateInterval
    public let isPeak: Bool

    public init(stretch: DateInterval, isPeak: Bool) {
        self.stretch = stretch
        self.isPeak = isPeak
    }
}

/// What the user does about the choice.
public enum LoadStep: Equatable, Sendable {
    /// A click at the place of a bar, by its number: a peak that has the bar is chosen whole.
    case bar(Int)
    /// A click on the number of the peak that began then.
    case peak(Date)
    /// Left and Right.
    case earlierBar, laterBar
    /// The two buttons `‹` and `›`.
    case previousPeak, nextPeak
    case clear
}

extension LoadDay {
    /// The bars of this choice: those of which it covers half or more. For ten minutes, and when a peak covers half of
    /// none, the one that it covers most, the first of equals. Nothing when it lies outside the chart.
    public func bars(of choice: LoadChoice) -> ClosedRange<Int>? {
        let covered = (0..<Self.barCount).map { covers($0, of: choice.stretch) }
        let most = covered.max() ?? 0
        guard most > 0 else { return nil }
        let half = covered.indices.filter { covered[$0] >= Self.barLength / 2 }
        if choice.isPeak, let first = half.first, let last = half.last { return first...last }
        let one = covered.firstIndex(of: most) ?? 0
        return one...one
    }

    /// What is chosen after this step. Nothing after `clear`. A step that leads nowhere leaves the choice as it was.
    public func choice(after step: LoadStep, from choice: LoadChoice?) -> LoadChoice? {
        switch step {
        case .clear: nil
        case .bar(let place): choiceOfClick(at: place)
        case .peak(let began):
            peaks.first { $0.stretch.start == began }.map(Self.choice(of:)) ?? choice
        case .earlierBar: barBeside(choice, by: -1)
        case .laterBar: barBeside(choice, by: 1)
        case .previousPeak, .nextPeak: peak(step, from: choice).map(Self.choice(of:)) ?? choice
        }
    }

    /// Whether there is a peak for `‹` or for `›` to go to.
    public func has(_ step: LoadStep, from choice: LoadChoice) -> Bool {
        peak(step, from: choice) != nil
    }

    /// The load that the chart of this day shows for a choice: that of its bar, and of the first one for a peak.
    public func load(of choice: LoadChoice) -> Double? {
        bars(of: choice).flatMap { loads[$0.lowerBound] }
    }

    /// The same choice on this day, which is mostly a later one than that on which it was made. A peak has its new end.
    /// Nothing when it has left the chart, or when the clock was set back and it begins at or after the chart's end.
    ///
    /// A click on a notification may ask for a peak that there is not, as one from before the limit moved (plan 10,
    /// D9). Where rows lie under it and none of its bars is overloaded it is ten minutes as any other. Without a row
    /// there, as on a day that could not be read, nothing speaks against it, and it stays.
    public func kept(_ choice: LoadChoice) -> LoadChoice? {
        guard choice.stretch.end > start, choice.stretch.start < end else { return nil }
        guard choice.isPeak else { return choice }
        let same = peaks.first {
            $0.stretch.start < choice.stretch.end && $0.stretch.end > choice.stretch.start
        }
        if let same { return Self.choice(of: same) }
        guard let under = bars(of: choice), under.contains(where: { hasRow[$0] }),
            !under.contains(where: isOverloaded(at:))
        else { return choice }
        let ten = bars(of: LoadChoice(stretch: choice.stretch, isPeak: false))
        return ten.map { choiceOfBar($0.lowerBound) }
    }

    /// The peak that is chosen, by when it began.
    func peak(of choice: LoadChoice) -> Peak? {
        peaks.first { $0.stretch.start == choice.stretch.start }
    }

    /// The peaks that have a bar on the chart, the oldest first.
    private var peaksOnChart: [Peak] {
        peaks.filter { bars(of: Self.choice(of: $0)) != nil }
    }

    /// The peak before or after this choice, by when it began.
    private func peak(_ step: LoadStep, from choice: LoadChoice?) -> Peak? {
        guard let began = choice?.stretch.start else { return nil }
        return step == .previousPeak
            ? peaksOnChart.last { $0.stretch.start < began }
            : peaksOnChart.first { $0.stretch.start > began }
    }

    /// A peak has the bars that it covers, and one that it touches that is overloaded. Of two the higher one.
    private func choiceOfClick(at place: Int) -> LoadChoice {
        let above = isOverloaded(at: place)
        let there = peaksOnChart.filter {
            bars(of: Self.choice(of: $0))?.contains(place) == true
                || above && covers(place, of: $0.stretch) > 0
        }
        return there.max { $0.load < $1.load }.map(Self.choice(of:)) ?? choiceOfBar(place)
    }

    private func isOverloaded(at place: Int) -> Bool {
        cores.map { LoadLevel(loads[place] ?? 0, cores: $0).isOverloaded } ?? false
    }

    /// The bar beside the first or the last one of the choice, and without a choice the last of the chart.
    private func barBeside(_ choice: LoadChoice?, by step: Int) -> LoadChoice {
        guard let bars = choice.flatMap({ bars(of: $0) }) else {
            return choiceOfBar(Self.barCount - 1)
        }
        let beside = (step < 0 ? bars.lowerBound : bars.upperBound) + step
        return choiceOfBar(min(max(beside, 0), Self.barCount - 1))
    }

    private func choiceOfBar(_ place: Int) -> LoadChoice {
        LoadChoice(
            stretch: DateInterval(start: starts(ofBar: place), duration: Self.barLength),
            isPeak: false)
    }

    /// When the bar at this place begins.
    func starts(ofBar place: Int) -> Date { start + Double(place) * Self.barLength }

    /// So many seconds of the bar lie in the stretch.
    private func covers(_ place: Int, of stretch: DateInterval) -> Double {
        let from = max(starts(ofBar: place), stretch.start)
        let to = min(starts(ofBar: place) + Self.barLength, stretch.end)
        return max(0, to.timeIntervalSince(from))
    }

    private static func choice(of peak: Peak) -> LoadChoice {
        LoadChoice(stretch: peak.stretch, isPeak: true)
    }
}

/// What the record says of a choice.
public struct LoadAnswer: Equatable, Sendable {
    /// What was asked.
    public let choice: LoadChoice
    /// Why it has no row. Nothing when it has one.
    public let silence: Silence?
    /// What used the CPU in it, each process at its highest, the heaviest first.
    public let processes: [ProcessUse]
    /// The highest load of its rows. Nothing without a row.
    public let load: Double?

    public init(
        choice: LoadChoice, silence: Silence? = nil, processes: [ProcessUse] = [],
        load: Double? = nil
    ) {
        self.choice = choice
        self.silence = silence
        self.load = load
        self.processes = processes
    }
}

extension Engine {
    /// A record that cannot be read is told of when a row is written. Here it says nothing of the choice.
    public func answer(to choice: LoadChoice) -> LoadAnswer {
        LoadAnswer(
            choice: choice, silence: (try? silence(in: choice.stretch)) ?? nil,
            processes: (try? processes(in: choice.stretch)) ?? [],
            load: (try? minutes(in: choice.stretch))?.map(\.load).max())
    }
}
