/// The type of the design: `docs/design/SPEC.md`, section 9. A test holds it equal to `docs/design/tokens.json`.
public enum TypeToken: String, CaseIterable, Sendable {
    /// The one large number of a view: Load and Disk only.
    case figure = "type.figure"
    /// Health values.
    case value = "type.value"
    /// The name of a view, the title of the sheet.
    case title = "type.title"
    /// The line of words in the popover.
    case line = "type.line"
    /// The sidebar and the popover; headings in semibold.
    case body = "type.body"
    /// Rows of a list and buttons; names in medium.
    case row = "type.row"
    /// Column headers, in medium, and the read time.
    case caption = "type.caption"
    /// The axes of a chart.
    case axis = "type.axis"
    /// Paths.
    case path = "type.path"

    public enum Weight: String, Sendable { case regular, medium, semibold }

    public var size: Double { values.size }
    /// The height of a line.
    public var line: Double { values.line }
    public var weight: Weight { values.weight }
    /// SF Mono in place of SF Pro.
    public var isMono: Bool { self == .path }

    private var values: (size: Double, line: Double, weight: Weight) {
        switch self {
        case .figure: (40, 44, .medium)
        case .value: (17, 20, .medium)
        case .title: (15, 20, .semibold)
        case .line: (13, 18, .semibold)
        case .body: (13, 18, .regular)
        case .row: (12, 16, .regular)
        case .caption: (11, 16, .regular)
        case .axis: (10, 12, .regular)
        case .path: (11, 16, .regular)
        }
    }
}
