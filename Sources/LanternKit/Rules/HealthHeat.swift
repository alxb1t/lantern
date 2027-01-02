import Foundation

// What is said of the heat: its state, its name, its words and its warning.

extension HeatState {
    public var status: Status {
        switch self {
        case .nominal, .fair: .ok
        case .serious: .watch
        case .critical: .warn
        }
    }
}

extension Heat {
    static let name = "Heat"

    var popoverWords: String { "heat \(state == .nominal ? "normal" : "\(state)")" }

    /// Whether it is to be told.
    var warns: Bool { state.status == .warn }

    /// The title and the text of its notification.
    static let noticeWords = ("Heat: critical", "macOS is slowing this Mac down.")
}

extension HealthWords {
    init(_ heat: Heat) {
        self.init(
            .value(heat.state == .nominal ? "Normal" : "\(heat.state)".capitalized),
            status: heat.state.status, unit: "thermal state",
            line: heat.degrees.map { String(format: "Now %.0f °C.", $0) }
                ?? "Degrees: not available.")
    }
}
