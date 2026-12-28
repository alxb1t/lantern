import Foundation
import LanternKit

/// The chart of a row of Hogs, by hour or by eight hours, in points from its top left: `docs/design/SPEC.md`,
/// section 10.
enum RowChartDrawing {
    static let width = 72.0
    static let height = 16.0

    /// Where the bars stand, and how high the busiest is.
    private static let base = 15.0
    private static let full = 14.0
    /// That of a time in which the process was not among the heaviest: it is seen that there is a record of it.
    private static let least = 0.8

    /// All that is drawn, the lowest first. `bars` are shares of the busiest, the oldest first; nothing where there is
    /// no record. The last one is now, and lit while there is data.
    static func parts(of bars: [Double?], isLit: Bool) -> [ColouredPart] {
        let pitch = width / Double(max(bars.count, 1))
        // Rounded as in the frames.
        let barWidth = (pitch * 2 / 3 * 100).rounded() / 100
        let marks = bars.enumerated().compactMap { place, share -> ColouredPart? in
            guard let share else { return nil }
            let height = max(share * full, least)
            return ColouredPart(
                part: .box(Double(place) * pitch, base - height, barWidth, height),
                colour: isLit && place == bars.count - 1 ? .textPrimary : .chartInk)
        }
        let line = DrawnPart(
            .outline([.move(CGPoint(0, base + 0.5)), .line(CGPoint(width, base + 0.5))]),
            .line(width: 1, hasRoundEnds: false))
        return marks + [ColouredPart(part: line, colour: .lineScale)]
    }
}
