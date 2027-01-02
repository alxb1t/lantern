/// What a view shows.
public enum Topic: String, CaseIterable, Codable, Sendable {
    case load, hogs, disk, health
}

extension Topic {
    /// The name on screen.
    public var name: String {
        switch self {
        case .load: "Load"
        case .hogs: "Hogs"
        case .disk: "Disk"
        case .health: "Health"
        }
    }

    /// The rows of the popover, which has another order than the window.
    static let inPopover = [Topic.load, .disk, .hogs, .health]
}
