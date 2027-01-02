import Foundation

/// A notification: `docs/design/SPEC.md`, section 6. It has no sound and no button.
public struct Notice: Equatable, Sendable {
    /// What the user switches on and off, each with its switch in the settings. The engine never has more than one of each
    /// under way, and waits for them in this order.
    public enum Subject: CaseIterable, Sendable {
        case overload, health
    }

    public enum Kind: Hashable, Sendable {
        case overload
        case health(HealthWarning)

        public var subject: Subject {
            switch self {
            case .overload: .overload
            case .health: .health
            }
        }
    }

    public let kind: Kind
    public let title: String
    public let text: String
    /// What a click on it opens.
    public let target: NoticeTarget

    public init(kind: Kind, title: String, text: String, target: NoticeTarget) {
        self.kind = kind
        self.title = title
        self.text = text
        self.target = target
    }
}

/// What of the health is told, each by itself: the SSD can warn in two ways, and the crashes have no state (plan 01,
/// D17). The names stand in the record: they never change.
public enum HealthWarning: String, CaseIterable, Sendable {
    case battery, selfTest, wear, heat, memory
}

/// What a click on a notification opens.
public enum NoticeTarget: Equatable, Sendable {
    /// The window on Load, with the peak chosen that lies in this stretch.
    case peak(DateInterval)
    /// The window on Health.
    case health
}

extension NoticeTarget {
    /// As a notification carries it, for macOS gives it back only at the click: that may be days later, and to another start
    /// of the app.
    public var entries: [String: String] {
        switch self {
        case .peak(let stretch):
            [
                "opens": "peak", "from": "\(stretch.start.timeIntervalSince1970)",
                "until": "\(stretch.end.timeIntervalSince1970)",
            ]
        case .health: ["opens": "health"]
        }
    }

    /// Nothing for entries that this Lantern does not know.
    public init?(_ entries: [String: String]) {
        switch entries["opens"] {
        case "health": self = .health
        case "peak":
            guard let from = entries["from"].flatMap(Double.init),
                let until = entries["until"].flatMap(Double.init), from <= until
            else { return nil }
            self = .peak(
                DateInterval(
                    start: Date(timeIntervalSince1970: from),
                    end: Date(timeIntervalSince1970: until)))
        default: return nil
        }
    }
}
