/// What the app is asked to open.
public enum Destination: Equatable, Sendable {
    case view(Topic)
    /// The window on the view that it showed last.
    case lastView
    case settings
}
