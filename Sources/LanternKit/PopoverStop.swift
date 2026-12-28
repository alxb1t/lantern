/// What the app is asked to open.
public enum Destination: Equatable, Sendable {
    case view(Topic)
    /// The window on the view that it showed last.
    case lastView
    case settings
}

/// A button of the popover, which the keyboard goes to.
public enum PopoverStop: Hashable, Sendable {
    case row(Topic)
    case openLantern
    case settings

    public var destination: Destination {
        switch self {
        case .row(let view): .view(view)
        case .openLantern: .lastView
        case .settings: .settings
        }
    }

    /// As they stand: the rows from the top, and then the footer from the left.
    static let all = rows + [.openLantern, .settings]
    static let rows = Topic.inPopover.map(PopoverStop.row)
}

/// A key that the popover takes.
public enum PopoverKey: Equatable, Sendable {
    /// To the row above, and below.
    case up, down
    /// Tab: to the next button, and with Shift to the one before.
    case next, back
    /// Presses the button.
    case press
    /// Escape.
    case close
    /// Command-Q.
    case quit

    /// The button to go to from one, or from none when no key was pressed yet. The arrows go to the rows and stay at
    /// the last one of a side. Tab goes round. Any other key moves nothing.
    public func moves(from stop: PopoverStop?) -> PopoverStop? {
        let (all, rows) = (PopoverStop.all, PopoverStop.rows)
        let place = stop.flatMap(all.firstIndex)
        switch self {
        case .up: return rows[max(0, min(place ?? rows.count, rows.count) - 1)]
        case .down:
            guard let place else { return rows[0] }
            return place < rows.count ? rows[min(place + 1, rows.count - 1)] : stop
        case .next: return all[((place ?? -1) + 1) % all.count]
        case .back: return all[((place ?? 0) + all.count - 1) % all.count]
        case .press, .close, .quit: return stop
        }
    }
}
