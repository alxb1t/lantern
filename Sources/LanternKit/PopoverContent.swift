import Foundation

/// All that the popover says, and none of how it looks: `docs/design/SPEC.md`, section 4.
public struct PopoverContent: Equatable, Sendable {
    public let sign: SignLook
    /// The line of words at the top.
    public let line: String
    /// From the top to the bottom.
    public let rows: [PopoverRow]
    /// Such as `Read 14:32:05`. Nothing without data.
    public let readTime: String?
    public var isOnBattery: Bool { sign == .dim }

    public init(_ overview: Overview, clock: ClockStyle = .system) {
        sign = SignLook(overview.now)
        guard let now = overview.now else {
            rows = Topic.inPopover.map { PopoverRow($0, value: [.soft(Self.notReadYet)]) }
            line = "No reading yet."
            readTime = nil
            return
        }
        rows = [
            .load(now, lastHour: overview.lastHour),
            PopoverRow(.disk, overview.disk) { ($0.words, $0.status) },
            PopoverRow(.hogs, overview.services) { ([.strong($0.words)], $0.status) },
            PopoverRow(.health, overview.health) { health in
                guard let worst = health.worst, let words = health.words(for: worst) else {
                    return nil
                }
                return ([.strong(words)], health.status(of: worst))
            },
        ]
        line = Self.line(of: rows, now: now, clock: clock)
        readTime = now.readTime(clock)
    }

    fileprivate static let notReadYet = "reading"
    fileprivate static let notAvailable = "not available"

    /// The first of the seven cases that applies. The first, that there is no data, is not among these. A view of which
    /// nothing is known has no state, and does not count.
    static func line(of rows: [PopoverRow], now: Now, clock: ClockStyle) -> String {
        let warnings = rows.count { $0.status == .warn }
        let watched = rows.filter { $0.status == .watch }.map(\.view)
        if warnings > 0 {
            return "\(inWords(warnings)) \(warnings == 1 ? "warning" : "warnings")."
        }
        if watched.count > 1 { return "\(inWords(watched.count)) things to look at." }
        if watched == [.load] { return "Overloaded since \(clock.words(for: now.levelSince))." }
        if !watched.isEmpty { return "One thing to look at." }
        if now.load.level == .busy { return "Busy since \(clock.words(for: now.levelSince))." }
        return "All quiet."
    }

    private static func inWords(_ count: Int) -> String {
        ["No", "One", "Two", "Three", "Four"][count]
    }
}

/// One row of the popover: a view, with what matters most of it. It opens the window on that view.
public struct PopoverRow: Equatable, Sendable {
    /// A few words, by how much they weigh.
    public enum Words: Equatable, Sendable {
        case strong(String)
        case soft(String)
        /// With the mark of the state before them.
        case marked(Status, String)

        public var text: String {
            switch self {
            case .strong(let text), .soft(let text), .marked(_, let text): text
            }
        }
    }

    /// What stands at the right.
    public enum Side: Equatable, Sendable {
        case nothing
        case state(Words)
        case chart(LoadBars)
        /// In place of the chart.
        case noHistory(String)
    }

    public let view: Topic
    public let value: [Words]
    /// The state of the view, which the edge of the row shows too. Nothing when nothing is known of it.
    public let status: Status?
    public let side: Side

    init(_ view: Topic, value: [Words], status: Status? = nil, side: Side = .nothing) {
        self.view = view
        self.value = value
        self.status = status
        self.side = side
    }

    /// A row with its state at the right.
    fileprivate init<Value>(
        _ view: Topic, _ answer: Answer<Value>, words: (Value) -> (value: [Words], Status?)?
    ) {
        switch answer {
        case .notReadYet: self.init(view, value: [.soft(PopoverContent.notReadYet)])
        case .read(let value):
            guard let (words, status) = words(value) else { fallthrough }
            self.init(
                view, value: words, status: status,
                side: status.map { .state($0 == .ok ? .soft("ok") : .marked($0, "\($0)")) }
                    ?? .nothing)
        case .notAvailable: self.init(view, value: [.soft(PopoverContent.notAvailable)])
        }
    }

    fileprivate static func load(_ now: Now, lastHour: [Minute]?) -> PopoverRow {
        let level = now.load.level
        return PopoverRow(
            .load,
            value: [
                .strong(String(format: "%.1f", now.load.oneMinute)),
                level == .overloaded
                    ? .marked(level.status, "overloaded") : .soft(level == .busy ? "busy" : "calm"),
            ], status: level.status,
            side: lastHour.map { .chart(.lastHour($0, and: now)) } ?? .noHistory("no history yet"))
    }

    public var name: String { view.name }

    /// What VoiceOver says of it.
    public var label: String {
        let side: String? =
            switch side {
            case .nothing: nil
            case .state(let words): words.text
            case .chart: "Load, last hour"
            case .noHistory(let text): text
            }
        return ([name, value.map(\.text).joined(separator: " ")] + [side].compactMap(\.self))
            .joined(separator: ", ")
    }
}

extension Now {
    /// When it was read: `Read 14:32:05`. On battery that is longer ago, and the seconds do not matter.
    func readTime(_ clock: ClockStyle) -> String {
        isOnMains
            ? "Read \(clock.words(for: date, withSeconds: true))"
            : "Read \(clock.words(for: date)), on battery"
    }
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

// The values in words, as short as a row needs them.

extension Disk {
    fileprivate var words: [PopoverRow.Words] {
        let free = BytesInWords.onDisk(freeBytes)
        let all = BytesInWords.onDisk(bytes)
        // `86 GB free of 460`: a unit that is that of the first number is not said twice.
        let unit = free.drop { $0 != " " }
        return [
            .strong(free),
            .soft("free of " + (all.hasSuffix(unit) ? String(all.dropLast(unit.count)) : all)),
        ]
    }
}

extension UnwellServices {
    fileprivate var words: String {
        let (count, kind) =
            crashLooping > 0 ? (crashLooping, "crash-looping") : (failing, "failing")
        return count == 0
            ? "nothing failing" : "\(count) \(kind) \(count == 1 ? "service" : "services")"
    }
}

extension Health {
    /// One value, such as `battery 80%`. Nothing for what is not there, and for what has no state.
    fileprivate func words(for value: HealthValue) -> String? {
        switch value {
        case .battery: battery?.value.words
        case .drive: drive?.value.words
        case .heat: (heat?.value.state).map { "heat \($0 == .nominal ? "normal" : "\($0)")" }
        case .memory: memory?.value.words
        case .crashes, .disk: nil
        }
    }
}

extension Battery {
    fileprivate var words: String {
        status == .warn ? "battery needs service" : "battery \(capacityPercent)%"
    }
}

extension Drive {
    fileprivate var words: String {
        if hasFailed { return "SSD failing" }
        // The wear is told only when it is what is wrong.
        if let log, (status ?? .ok) > .ok { return "SSD wear \(log.percentageUsed)%" }
        return "SSD verified"
    }
}

extension MemoryUse {
    /// The swap says how much room is missing. Where macOS does not give it, the pressure is told.
    fileprivate var words: String {
        if let memory { return "swap \(BytesInWords.inMemory(memory.swapUsedBytes))" }
        return "memory pressure \(pressure ?? .normal)"
    }
}
