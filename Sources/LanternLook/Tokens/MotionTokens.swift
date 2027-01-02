/// What the app moves itself: `docs/design/SPEC.md`, section 10, *Motion*. A test holds these equal to
/// `docs/design/tokens.json`. Each has its rule for *Reduce motion*.
public enum MotionToken: String, CaseIterable, Sendable {
    case lanternLight = "the light of the lantern sign"
    case scanSymbol = "the scan symbol"
    case progressLine = "the progress line of the scan"

    /// The time of one change, turn or step.
    public var seconds: Double {
        switch self {
        case .lanternLight: 1.2
        case .scanSymbol: 1.6
        case .progressLine: 0.3
        }
    }

    /// The rule in the words of the design. No view reads it: each that moves has its rule written in it. It is held
    /// for the design, and a test holds it to the words there.
    public var reduced: String {
        switch self {
        case .lanternLight: "changes at once"
        case .scanSymbol: "stands still"
        case .progressLine: "moves in steps, without a transition"
        }
    }
}
