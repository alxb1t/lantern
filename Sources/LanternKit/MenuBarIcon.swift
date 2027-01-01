import Foundation

/// How the lantern in the menu bar is drawn: its light grows with the load.
public enum IconLook: CaseIterable, Sendable {
    case calm, busy, overloaded, noData

    init(_ level: LoadLevel) {
        switch level {
        case .calm: self = .calm
        case .busy: self = .busy
        case .overloaded: self = .overloaded
        }
    }
}

/// What the icon in the menu bar shows.
public struct MenuBarIcon: Equatable, Sendable {
    public var look: IconLook
    /// Whether it carries the dot: some view is at *warn*. A *watch* gives none (plan 02, D2), and without data there is
    /// none (plan 12, D13).
    public var isMarked: Bool

    public init(look: IconLook = .noData, isMarked: Bool = false) {
        self.look = look
        self.isMarked = isMarked
    }

    /// What VoiceOver says of it: its look, and then `warning` where it carries the dot.
    public var label: String {
        let said =
            switch look {
            case .calm: "\(Lantern.name), load calm"
            case .busy: "\(Lantern.name), load busy"
            case .overloaded: "\(Lantern.name), overloaded"
            case .noData: "\(Lantern.name), no data yet"
            }
        return isMarked ? said + ", warning" : said
    }
}

/// The rule of the icon. Its look changes only after two readings of the load in a row agree on a new one, so that it does
/// not flicker. That there is no data shows at once, and so does the first reading after it.
struct IconRule {
    private(set) var icon = MenuBarIcon()
    /// The look that the last reading asked for, when it is another than the one that shows.
    private var asked: IconLook?
    /// When the last reading was made that was taken in.
    private var lastReading: Date?

    mutating func follow(_ change: Engine.Change, of engine: Engine) async {
        // Somebody who listens late may hear of a reading when the data has ended again.
        if change != .noData, let now = await engine.now {
            take(now)
        } else {
            icon.look = .noData
            asked = nil
            lastReading = nil
        }
        icon.isMarked = await engine.hasWarning
    }

    /// Takes in a reading, once: a change tells that there is something new, and that need not be the load.
    private mutating func take(_ now: Now) {
        guard now.date != lastReading else { return }
        lastReading = now.date
        let look = IconLook(now.load.level)
        if look == icon.look || look == asked || icon.look == .noData {
            icon.look = look
            asked = nil
        } else {
            asked = look
        }
    }
}

extension Engine {
    /// Whether any view is at *warn*, by the one rule of the popover and the window (plan 12, row 18): without data no
    /// view has a state. The last hour is not in it, so no row is asked of the record.
    var hasWarning: Bool {
        let overview = overview(withLastHour: false)
        return Topic.allCases.contains { overview.status(of: $0) == .warn }
    }
}
