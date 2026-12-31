import Foundation
import LanternKit

/// The chart of the last hour in the popover, in points from its top left: `docs/design/SPEC.md`, section 10.
enum HourChartDrawing {
    static let width = 84.0
    static let height = 28.0
    static let nowDiscRadius = 5.0
    /// For a load of one, on a Mac of 10 cores on a day without a load above 20.
    static let pointsPerLoad = 1.25

    /// Where the bars stand.
    private static let base = 26.0
    /// From the baseline to the top of the scale: a load of 20 on the Mac of the frames.
    private static let plotHeight = 20 * pointsPerLoad

    /// All that is drawn, the lowest first.
    static func parts(of bars: LoadBars) -> [ColouredPart] {
        let pitch = width / Double(bars.loads.count)
        // Rounded as in the frames.
        let barWidth = (pitch * 2 / 3 * 100).rounded() / 100
        let unit = plotHeight / bars.scale.top
        let limitHeight = bars.scale.limit * unit
        let line = base - limitHeight
        var parts: [ColouredPart] = []
        for (place, load) in bars.loads.enumerated() {
            guard let load else { continue }
            let isNow = place == bars.loads.count - 1
            let x = Double(place) * pitch
            let bar = load * unit
            let below = min(bar, limitHeight)
            if isNow {
                let top = CGPoint(x + barWidth / 2, base - below)
                parts.insert(
                    ColouredPart(
                        part: DrawnPart(.disc(top, radius: nowDiscRadius)), colour: .chartNow),
                    at: 0)
            }
            parts.append(
                ColouredPart(
                    part: .box(x, base - below, barWidth, below),
                    colour: isNow ? .textPrimary : .chartInk))
            if bar > below {
                // Overloaded.
                parts.append(
                    ColouredPart(
                        part: .box(x, base - bar, barWidth, bar - below), colour: .stateWatch))
            }
        }
        var steps: [DrawnPart.Step] = [
            .move(CGPoint(0, base + 0.5)), .line(CGPoint(width, base + 0.5)),
        ]
        if bars.scale.lineWords != nil {
            steps.insert(
                contentsOf: [.move(CGPoint(0, line)), .line(CGPoint(width, line))], at: 0)
        }
        let lines = DrawnPart(.outline(steps), .line(width: 1, hasRoundEnds: false))
        return parts + [ColouredPart(part: lines, colour: .chartInk)]
    }
}
