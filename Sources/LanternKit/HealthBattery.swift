import Foundation

// What is said of the battery: its state, its name, its words and its warning.

extension Battery {
    static let name = "Battery"

    /// What macOS calls a battery with which all is well: System Information says `Normal`, and the same tool says
    /// `Good` when code asks it.
    private static let normalConditions: Set = ["Normal", "Good"]

    var isNormal: Bool { Self.normalConditions.contains(condition) }

    /// macOS's own condition alone (plan 06, D1): what the battery still holds only falls, and a *watch* for it would
    /// never let go.
    public var status: Status { isNormal ? .ok : .warn }

    var popoverWords: String {
        status == .warn ? "battery needs service" : "battery \(capacityPercent)%"
    }

    /// Whether it is to be told.
    var warns: Bool { status == .warn }

    /// The title and the text of its notification. A battery that is not there counts as one of no figures.
    static func noticeWords(_ battery: Battery?) -> (String, String) {
        let cycles = battery?.cycles ?? 0
        return (
            "Battery: service recommended",
            "Maximum capacity \(battery?.capacityPercent ?? 0)% of the design, after "
                + "\(cycles) \(cycles == 1 ? "cycle" : "cycles")."
        )
    }
}

extension HealthWords {
    init(_ battery: Battery) {
        let design = battery.designCycles.map { " of \($0)" } ?? ""
        let cycles = battery.cycles == 1 && design.isEmpty ? "cycle" : "cycles"
        // macOS's own word, but for those that all mean normal.
        let condition =
            battery.isNormal
            ? "Normal"
            : battery.condition.prefix(1).uppercased() + battery.condition.dropFirst().lowercased()
        self.init(
            .value("\(battery.capacityPercent)%"), status: battery.status,
            unit: "of design capacity",
            line: "\(battery.cycles)\(design) \(cycles). Condition: \(condition).")
    }
}
