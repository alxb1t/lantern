/// How a chart of the load stands against the limit of the overload: the scale, the line and what stands at it. Both
/// charts go by it, and what draws them knows no cores (plan 10, D5 and D8).
public struct LoadScale: Equatable, Sendable {
    /// The load of the limit on this Mac. What of a bar is above it, was overloaded.
    public let limit: Double
    /// The load at the top of the plot: twice the cores, or that of the highest bar when it is higher.
    public let top: Double
    /// What stands for the line of the limit: the load of it. Nothing when there is no line: below the limit, and when
    /// nothing is known of the Mac.
    public let lineWords: String?

    init(cores: Int?, loads: [Double?]) {
        // A Mac of which nothing is known has the scale of that of the frames.
        let known = cores ?? 10
        limit = LoadLevel.overloadLimit(cores: known)
        let highest = loads.compactMap(\.self).max() ?? 0
        top = max(Double(2 * known), highest)
        lineWords = cores != nil && highest >= limit ? Load.words(for: limit) : nil
    }
}
