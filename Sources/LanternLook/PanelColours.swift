import LanternKit

/// A rounded box with something on it: `docs/design/SPEC.md`, section 10.
enum PanelKind: Sendable {
    case inWindow
    /// It is a button, and shows the pointer.
    case rowOfPopover

    func fill(isHovered: Bool = false, isPressed: Bool = false) -> ColourToken {
        switch self {
        case .inWindow: .panel
        case .rowOfPopover: isPressed ? .panelPressed : isHovered ? .panelHover : .panelPopover
        }
    }

    /// The state of what is on it, when that has one.
    func edge(_ status: Status?) -> ColourToken {
        switch status {
        case .watch: .panelEdgeWatch
        case .warn: .panelEdgeWarn
        case .ok, nil: self == .inWindow ? .panelEdge : .panelPopoverEdge
        }
    }
}
