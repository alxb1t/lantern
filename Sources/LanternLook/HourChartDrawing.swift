import Foundation
import LanternKit

/// The chart of the last hour in the popover, in points from its top left: `docs/design/SPEC.md`, section 10.
enum HourChartDrawing {
    static let width = 84.0
    static let height = 28.0
    static let nowDiscRadius = 5.0
    /// For a load of one, on a Mac of 10 cores.
    static let pointsPerLoad = 1.25

    /// Where the bars stand.
    private static let base = 26.0
    /// The line of the cores is as high on every Mac, for the levels go with the cores. A bar is cut off at twice that.
    private static let coresHeight = 10 * pointsPerLoad

    /// All that is drawn, the lowest first.
    static func parts(of bars: LoadBars) -> [ColouredPart] {
        let pitch = width / Double(bars.loads.count)
        // Rounded as in the frames.
        let barWidth = (pitch * 2 / 3 * 100).rounded() / 100
        let line = base - coresHeight
        var parts: [ColouredPart] = []
        for (place, load) in bars.loads.enumerated() {
            guard let load else { continue }
            let isNow = place == bars.loads.count - 1
            let x = Double(place) * pitch
            let bar = min(load / Double(bars.cores), 2) * coresHeight
            let below = min(bar, coresHeight)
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
                // Work waited.
                parts.append(
                    ColouredPart(
                        part: .box(x, base - bar, barWidth, bar - below), colour: .stateWatch))
            }
        }
        let lines = DrawnPart(
            .outline([
                .move(CGPoint(0, line)), .line(CGPoint(width, line)),
                .move(CGPoint(0, base + 0.5)), .line(CGPoint(width, base + 0.5)),
            ]), .line(width: 1, hasRoundEnds: false))
        return parts + [ColouredPart(part: lines, colour: .chartInk)]
    }
}
