import Foundation
import LanternKit

/// The trend of a value of the health, in points from its top left: `docs/design/SPEC.md`, sections 5.4 and 10. The
/// frames draw it 196 wide, and the components 180.
struct TrendDrawing {
    static let width = 196.0
    static let height = 52.0
    static let nowDiscRadius = 6.5

    /// The words under it stand on this line.
    static let labelBaseline = 50.0

    /// All that is drawn, the lowest first.
    private(set) var parts: [ColouredPart] = []
    private(set) var words: [Words] = []

    struct Words: Equatable {
        enum Side { case leading, centre, trailing }

        let text: String
        /// Where its left end, its middle or its right end stands, by its side.
        let x: Double
        let side: Side
        /// No further right than this does it end, however wide it is.
        var end = Double.infinity
        var colour = ColourToken.textSecondary
        /// The label `now`, which is lit.
        var isNow = false

        /// Where it begins when it is so wide.
        func left(width: Double) -> Double {
            let before =
                switch side {
                case .leading: 0.0
                case .centre: width / 2
                case .trailing: width
                }
            return min(x - before, end - width)
        }
    }

    /// Where the marks stand.
    private static let base = 38.0
    /// The first day ends no further right than this far from the right: at 166 of 196.
    private static let roomAfterFirstDay = 30.0

    /// The battery's scale, in percent, which grows when a value lies outside it, and how high it is.
    private static let battery = 74.0...90.0
    private static let lineHeight = 35.0
    /// In the first weeks the points of the line are so far apart at the most, and it takes so much at the most.
    private static let pointApart = 9.0
    private static let shortLine = 54.0
    /// How far the last point lies left of the right edge, and the last tick.
    private static let dotRoom = 3.5
    private static let tickRoom = 1.0

    /// For an hour and for a report, until the highest bar would pass this.
    private static let pointsPerHour = 6.0
    private static let pointsPerReport = 8.0
    private static let highestBar = 30.0
    private static let leastBar = 2.0

    private let width: Double
    /// From one week to the next.
    private var pitch: Double { width / Double(HealthTrend.weeks) }

    init(_ trend: HealthTrend, width: Double = TrendDrawing.width) {
        self.width = width
        // Where the first day of a short trend stands.
        var start = width - Self.dotRoom
        switch trend.marks {
        case .line(let points, let limit):
            start = addLine(points, limit: limit, age: trend.age)
        case .ticks(let ticks):
            addTicks(ticks)
            start -= shortLength(of: trend.age)
        case .hours(let hours):
            addBars(hours, perUnit: Self.pointsPerHour)
            start -= shortLength(of: trend.age)
        case .reports(let reports):
            addBars(reports.map { Double($0) }, perUnit: Self.pointsPerReport)
            // Under the first bar.
            start = barLeft(0, of: reports.count) + barWidth / 2
        }
        parts.append(line(at: Self.base + 0.5))
        addWords(age: trend.age, meaning: trend.meaning, start: start)
    }

    /// From one point of a short line to the next.
    private static func step(days: Int) -> Double {
        min(pointApart, shortLine / Double(max(days - 1, 1)))
    }

    /// How long the line of so many days is. Nothing but for the first weeks.
    private func shortLength(of age: HealthTrend.Age) -> Double {
        guard case .firstWeeks(let days, _) = age else { return 0 }
        return Double(days - 1) * Self.step(days: days)
    }

    /// Says where the line begins.
    private mutating func addLine(
        _ points: [HealthTrend.Point], limit: Double, age: HealthTrend.Age
    ) -> Double {
        let values = points.map(\.value)
        // A value outside the scale makes it grow to the next full ten, as in the frame in which all is well.
        var (low, high) = (Self.battery.lowerBound, Self.battery.upperBound)
        for value in values {
            if value < low { low = (value / 10).rounded(.down) * 10 }
            if value > high { high = (value / 10).rounded(.up) * 10 }
        }
        func height(_ value: Double) -> Double {
            Self.base - (value - low) * Self.lineHeight / (high - low)
        }
        let last = width - Self.dotRoom
        let step =
            switch age {
            case .firstDay: 0.0
            case .firstWeeks(let days, _): Self.step(days: days)
            // The whole scale: from the left edge to the last point.
            case .months: last / Double(HealthTrend.weeks - 1)
            }
        let places = points.map { CGPoint(last - Double($0.ago) * step, height($0.value)) }

        // On a full point and a half, as in the frames.
        parts.append(line(at: height(limit).rounded() + 0.5, dash: [1, 3]))
        if places.count > 1, let first = places.first {
            parts.append(
                ColouredPart(
                    part: DrawnPart(
                        .outline([.move(first)] + places.dropFirst().map { .line($0) }),
                        .line(width: 1.5, hasRoundEnds: false)),
                    colour: .chartInk))
        }
        if let end = places.last {
            addDisc(end)
            parts.append(
                ColouredPart(part: DrawnPart(.disc(end, radius: 2.75)), colour: .textPrimary))
        }
        return places.first.map { Double($0.x) } ?? last
    }

    private mutating func addTicks(_ ticks: [Bool]) {
        let last = width - Self.tickRoom
        if ticks.last == true { addDisc(CGPoint(last, Self.base - 10)) }
        for (place, isThere) in ticks.enumerated() where isThere {
            let ago = ticks.count - 1 - place
            let x = last - Double(ago) * pitch
            parts.append(
                ColouredPart(
                    part: DrawnPart(
                        .outline([
                            .move(CGPoint(x, Self.base)), .line(CGPoint(x, Self.base - 10)),
                        ]), .line(width: 1.6, hasRoundEnds: false)),
                    colour: ago == 0 ? .textPrimary : .chartInk))
        }
    }

    /// Two thirds of the pitch, rounded as in the frames.
    private var barWidth: Double { (pitch * 2 / 3 * 100).rounded() / 100 }

    /// The last of the bars ends the scale.
    private func barLeft(_ place: Int, of count: Int) -> Double {
        Double(HealthTrend.weeks - count + place) * pitch
    }

    /// Nothing for a week without a reading.
    private mutating func addBars(_ values: [Double?], perUnit: Double) {
        let highest = values.compactMap(\.self).max() ?? 0
        let unit = highest > 0 ? min(perUnit, Self.highestBar / highest) : perUnit
        for (place, value) in values.enumerated() {
            guard let value else { continue }
            let isNow = place == values.count - 1
            let x = barLeft(place, of: values.count)
            // However little it is, it is seen: else it would look like less than the dot of an empty week.
            let height = value > 0 ? max(value * unit, Self.leastBar) : 0
            if isNow {
                // An empty week of now is a small dot, so that it is seen that there is a record of it.
                let dot = CGPoint(x + barWidth / 2, Self.base - 2.5)
                addDisc(height > 0 ? CGPoint(dot.x, Self.base - height) : dot)
                if height == 0 {
                    parts.append(
                        ColouredPart(
                            part: DrawnPart(.disc(dot, radius: 1.6)), colour: .textPrimary))
                }
            }
            if height > 0 {
                parts.append(
                    ColouredPart(
                        part: .box(x, Self.base - height, barWidth, height),
                        colour: isNow ? .textPrimary : .chartInk))
            }
        }
    }

    /// The disc of now, under all.
    private mutating func addDisc(_ centre: CGPoint) {
        parts.insert(
            ColouredPart(
                part: DrawnPart(.disc(centre, radius: Self.nowDiscRadius)), colour: .chartNow),
            at: 0)
    }

    /// Over the whole width.
    private func line(at y: Double, dash: [Double] = []) -> ColouredPart {
        ColouredPart(
            part: DrawnPart(
                .outline([.move(CGPoint(0, y)), .line(CGPoint(width, y))]),
                .line(width: 1, dash: dash, hasRoundEnds: false)),
            colour: .lineScale)
    }

    private mutating func addWords(age: HealthTrend.Age, meaning: String, start: Double) {
        switch age {
        case .firstDay:
            words = [Words(text: meaning, x: 0, side: .leading)]
        case .firstWeeks(_, let first):
            words = [
                Words(text: meaning, x: 0, side: .leading),
                Words(text: first, x: start, side: .centre, end: width - Self.roomAfterFirstDay),
            ]
        case .months(let left):
            words = [
                Words(text: left, x: 0, side: .leading),
                Words(text: meaning, x: width / 2 + 10, side: .centre),
            ]
        }
        words.append(
            Words(text: "now", x: width, side: .trailing, colour: .textPrimary, isNow: true))
    }
}
