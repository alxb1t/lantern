/// How the lantern sign is drawn: it tells how fresh the figures beside it are. It is no state.
public enum SignLook: CaseIterable, Sendable {
    /// They are read on schedule, on mains.
    case lit
    /// They are older: the Mac is on battery.
    case dim
    /// There is no data.
    case out

    init(_ now: Now?) {
        self = now.map { $0.isOnMains ? .lit : .dim } ?? .out
    }

    /// What VoiceOver says of it.
    public var label: String {
        switch self {
        case .lit: "Readings are fresh"
        case .dim: "Readings are older"
        case .out: "No reading yet"
        }
    }
}
