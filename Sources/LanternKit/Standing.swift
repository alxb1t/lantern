import Foundation

/// How a start stands to the user: which of the variables of the trials count, and what follows from them
/// (plan 11, D8; plan 13, D13). The released app obeys none: they are for sessions and trials.
public struct Standing {
    /// What the environment says so that the window of a trial is seen by nobody.
    static let unseen = "LANTERN_UNSEEN"

    public enum Answer: Equatable, Sendable {
        /// The app of the user, with their record, their notifications and their login items.
        case usersOwn
        /// A folder of its own, or no bundle: it has macOS ask the user nothing (plan 07, D4), and leaves their login
        /// items alone, for its settings are not theirs.
        case apart
        /// A trial's bundle without a folder of its own, such as one opened by hand: it would take the app's record, so
        /// it does not start. With the words that say why, in one line.
        case refused(String)
    }

    public let answer: Answer
    public let isWindowUnseen: Bool
    /// What of the environment counts: `DataFolder` is given this one.
    public let environment: [String: String]
    /// What is to be said of the variables that are set and do not count.
    public let ignored: String?

    /// `identifier` is that of the bundle, and nothing without one, as `swift run app` starts it. A trial's ends in
    /// `.trial`.
    public init(environment: [String: String], identifier: String?) {
        let isTrial = identifier?.hasSuffix(".trial") ?? false
        let obeys = identifier == nil || isTrial
        let set = [DataFolder.variable, Self.unseen].filter { environment[$0] != nil }
        var counted = environment
        if !obeys { for variable in set { counted[variable] = nil } }
        self.environment = counted
        let hasFolder = counted[DataFolder.variable] != nil
        if isTrial, !hasFolder {
            answer = .refused(
                "A trial of \(Lantern.name) needs a folder of its own: set \(DataFolder.variable) to the full path of one"
            )
        } else {
            answer = identifier == nil || hasFolder ? .apart : .usersOwn
        }
        isWindowUnseen = counted[Self.unseen] != nil
        ignored =
            obeys || set.isEmpty
            ? nil
            : "\(set.joined(separator: " and ")) \(set.count == 1 ? "is" : "are") for trials: "
                + "\(Lantern.name) ignores \(set.count == 1 ? "it" : "them")"
    }

    /// The part that acts on the Mac, for the user's own start alone, and else the one that touches nothing. Only the one
    /// that is chosen is made.
    @MainActor
    public func choose<Part>(
        usersOwn: @autoclosure () -> Part, apart: @autoclosure () -> Part
    ) -> Part {
        answer == .usersOwn ? usersOwn() : apart()
    }
}
