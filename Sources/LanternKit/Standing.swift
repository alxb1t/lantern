import Foundation

/// How a start stands to the user: which of the variables of the trials count, and what follows from them
/// (plan 11, D8). The released app obeys none: they are for sessions and trials.
public struct Standing {
    /// What the environment says so that the window of a trial is seen by nobody.
    static let unseen = "LANTERN_UNSEEN"

    /// A folder of its own: it has macOS ask the user nothing (plan 07, D4), and leaves their login items alone, for
    /// its settings are not theirs.
    public let isApart: Bool
    public let isWindowUnseen: Bool
    /// What of the environment counts: `DataFolder` is given this one.
    public let environment: [String: String]
    /// What is to be said of the variables that are set and do not count.
    public let ignored: String?

    /// `identifier` is that of the bundle, and nothing without one, as `swift run app` starts it. A trial's ends in
    /// `.trial`.
    public init(environment: [String: String], identifier: String?) {
        let obeys = identifier?.hasSuffix(".trial") ?? true
        let set = [DataFolder.variable, Self.unseen].filter { environment[$0] != nil }
        var counted = environment
        if !obeys { for variable in set { counted[variable] = nil } }
        self.environment = counted
        isApart = identifier == nil || counted[DataFolder.variable] != nil
        isWindowUnseen = counted[Self.unseen] != nil
        ignored =
            obeys || set.isEmpty
            ? nil
            : "\(set.joined(separator: " and ")) \(set.count == 1 ? "is" : "are") for trials: "
                + "\(Lantern.name) ignores \(set.count == 1 ? "it" : "them")"
    }
}
