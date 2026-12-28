import LanternKit

/// What the sidebar goes to: a view, or the settings at its foot.
public enum SidebarPlace: Hashable, Sendable {
    case view(Topic)
    case settings

    var name: String {
        switch self {
        case .view(let view): view.name
        case .settings: "Settings"
        }
    }

    /// Its SF Symbol.
    var symbol: String {
        switch self {
        case .view(.load): "chart.bar"
        case .view(.hogs): "list.bullet"
        case .view(.disk): "internaldrive"
        case .view(.health): "waveform.path.ecg"
        case .settings: "gearshape"
        }
    }
}

/// The colours of an item of the sidebar in each of its states: `docs/design/SPEC.md`, section 10, *View switch*.
struct SidebarItemLook: Equatable {
    let fill: ColourToken?
    let text: ColourToken
    let symbol: ColourToken
    let isBold: Bool

    /// How much is seen of an item that cannot be used.
    static let disabledOpacity = 0.45

    init(
        _ place: SidebarPlace, isSelected: Bool = false, isHovered: Bool = false,
        isPressed: Bool = false
    ) {
        isBold = isSelected
        guard !isSelected else {
            (fill, text, symbol) = (.fillSelected, .accent, .accent)
            return
        }
        fill = isPressed ? .fillPressed : isHovered ? .fillHover : nil
        text = place == .settings ? .textSecondary : .textPrimary
        symbol = .textSecondary
    }
}
