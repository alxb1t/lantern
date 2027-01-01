/// What the frame of the window says, and none of how it looks: `docs/design/SPEC.md`, section 5. What stands in its views
/// is not a part of it.
public struct WindowContent: Equatable, Sendable {
    public let sign: SignLook
    /// Such as `Read 14:32:05`, for the header of Load and of Health.
    public let readTime: String
    private let states: [Topic: Status]

    public init(_ overview: Overview, clock: ClockStyle = .system) {
        sign = SignLook(overview.now)
        readTime =
            overview.now?.readTime(clock) ?? overview.trouble?.wordsForNoData ?? "No reading yet"
        states = Dictionary(
            uniqueKeysWithValues: Topic.allCases.compactMap { view in
                overview.status(of: view).map { (view, $0) }
            })
    }

    /// The mark of a view in the sidebar: its state, when that is *watch* or *warn*.
    public func mark(of view: Topic) -> Status? {
        states[view].flatMap { $0 == .ok ? nil : $0 }
    }

    /// What VoiceOver says of a view in the sidebar, such as `Health, watch`.
    public func label(of view: Topic) -> String {
        [view.name, mark(of: view).map { "\($0)" }].compactMap(\.self).joined(separator: ", ")
    }
}
