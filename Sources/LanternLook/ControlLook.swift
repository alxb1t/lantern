/// The colours and lengths of the controls: `docs/design/SPEC.md`, sections 9 and 10. The controls themselves are the
/// system's, and are in `Controls.swift`.
enum ControlLook {
    /// Of a switch that is on and of the prominent button. Not `accent`: in dark that is too light for their white.
    static let tint = ColourToken.controlFill
    /// The text of a button without a border.
    static let link = ColourToken.accent
    static let symbolSide = 24.0

    static func symbol(inPointedRow: Bool) -> ColourToken {
        inPointedRow ? .textPrimary : .textSecondary
    }
}

/// What a button that is one symbol does. So none can be without its label.
public enum SymbolAction: Hashable, Sendable {
    case settings
    case previousPeak
    case nextPeak
    case showInFinder
    case copyPath
    /// Takes a folder off the list, named as it is written there.
    case removeFolder(String)

    var symbol: String {
        switch self {
        case .settings: "gearshape"
        case .previousPeak: "chevron.left"
        case .nextPeak: "chevron.right"
        case .showInFinder: "folder"
        case .copyPath: "doc.on.doc"
        case .removeFolder: "minus"
        }
    }

    /// What VoiceOver says of it.
    var label: String {
        switch self {
        case .settings: "Settings"
        case .previousPeak: "Previous peak"
        case .nextPeak: "Next peak"
        case .showInFinder: "Show in Finder"
        case .copyPath: "Copy path"
        case .removeFolder(let folder): "Remove \(folder)"
        }
    }
}
