import Foundation

/// What was read of the services, and what of the list is opened, unfolded or made long.
public struct ServiceListing: Equatable, Sendable {
    /// Nothing before the first reading of them.
    public var services: [KnownService]?
    /// Whether it is known that macOS did not give them.
    public var isNotGiven = false
    /// Today. A time of this day is written as a time, and of another day as its day.
    public var now: Date
    public var home: String
    public var opened: ServiceID?
    /// The groups that were pressed. *Mine* and *Other software* start unfolded, *Apple* folded.
    public var unfolded: [ServiceOwner: Bool] = [:]
    /// The groups that show all their rows.
    public var long: Set<ServiceOwner> = []
    /// *Starts* of the opened one. Nothing until it is answered.
    public var starts: String?
    /// The run counts of Apple's that were asked for: `nil` in it where the Mac gave none.
    public var runsOfApples: [ServiceID: Int?] = [:]
    /// Whether the path of the opened one was copied a moment ago.
    public var isCopied = false

    public init(services: [KnownService]? = nil, now: Date, home: String) {
        self.services = services
        self.now = now
        self.home = home
    }
}

/// A place in the list where the keyboard can be: each can be pressed.
public enum ServiceStop: Hashable, Sendable {
    case service(ServiceID)
    /// The two buttons of the opened one.
    case finder(ServiceID)
    case copy(ServiceID)
    case group(ServiceOwner)
    case more(ServiceOwner)
}

extension HogsContent {
    /// The list of the services: `design/SPEC.md`, section 5.2.
    public struct Services: Equatable, Sendable {
        /// What stands in the header: `568 services, 1 failing`.
        public let headline: String
        /// Whether macOS gave none: then the headline stands where the list would.
        public let isNotGiven: Bool
        /// Then the column of the states is wider.
        public let isCrashLooping: Bool
        /// All that stands under the column headers, from the top.
        public let items: [ServiceItem]

        /// The detail of the opened service, when there is one.
        public var opened: OpenedService? {
            items.lazy.compactMap { if case .detail(let opened) = $0 { opened } else { nil } }.first
        }

        /// The places of the keyboard, from the top.
        public var stops: [ServiceStop] {
            items.flatMap { item -> [ServiceStop] in
                switch item {
                case .service(let row): [.service(row.id)]
                case .detail(let opened):
                    opened.path == nil ? [] : [.finder(opened.id), .copy(opened.id)]
                case .group(let group): [.group(group.owner)]
                case .more(let owner, _): [.more(owner)]
                }
            }
        }
    }

    public enum ServiceItem: Equatable, Identifiable, Sendable {
        case service(ServiceRow)
        /// Under the row of the opened one.
        case detail(OpenedService)
        case group(ServiceGroup)
        /// `Show 23 more`, with these words.
        case more(ServiceOwner, title: String)

        /// Each keeps its own, so that a view does not draw anew what has only moved.
        public enum ID: Hashable, Sendable {
            case stop(ServiceStop)
            case detail(ServiceID)
        }

        public var id: ID {
            switch self {
            case .service(let row): .stop(.service(row.id))
            case .detail(let opened): .detail(opened.id)
            case .group(let group): .stop(.group(group.owner))
            case .more(let owner, _): .stop(.more(owner))
            }
        }
    }

    public struct ServiceGroup: Equatable, Sendable {
        public let owner: ServiceOwner
        public let title: String
        public let count: Int
        /// `listed above` or `none failing`, or nothing.
        public let note: String
        public let isUnfolded: Bool
    }

    public struct ServiceRow: Equatable, Sendable {
        public let id: ServiceID
        public let owner: ServiceOwner
        public let name: String
        public let state: ServiceState
        public let stateWords: String
        public let since: String
        /// Empty while it is asked for.
        public let runs: String
        public let lastExit: String
        /// An exit code of 0 is written softly.
        public let isLastExitSoft: Bool
        public let isOpened: Bool

        /// What the pointer shows on the name, which a row may cut: the whole label.
        public var tooltip: String { name }

        /// What VoiceOver says of the row.
        public var spoken: String {
            var words = [name, stateWords, "since \(since)"]
            if !runs.isEmpty { words.append("\(runs) runs") }
            words.append("last exit \(lastExit)")
            return words.joined(separator: ", ")
        }
    }

    /// The detail of the opened service.
    public struct OpenedService: Equatable, Sendable {
        public let id: ServiceID
        /// What it runs, with the home folder written as `~`.
        public let command: String
        public let definedIn: String
        /// The whole path of the file, for the two buttons.
        public let path: String?
        public let starts: String
        public let lastRun: String
        public let failed: String
        public let isCopied: Bool

        public static let commandTitle = "Runs"
        public static let definedInTitle = "Defined in"
        public static let startsTitle = "Starts"
        public static let lastRunTitle = "Last run"
        public static let failedTitle = "Failed"
        public static let showInFinderTitle = "Show in Finder"

        public var copyTitle: String { isCopied ? "Copied" : "Copy path" }

        /// What the pointer shows on the two lines that may be cut: all of each, as words from outside are shown by
        /// Lantern (plan 11, D6).
        public var commandTooltip: String { command.cleanedText }
        public var definedInTooltip: String { definedIn.cleanedText }
    }

    public static let serviceTitle = "Service"
    public static let stateTitle = "State"
    public static let sinceTitle = "Since"
    public static let runsTitle = "Runs"
    public static let lastExitTitle = "Last exit"
}

extension [KnownService] {
    /// Those in this state first, and then by name.
    fileprivate func sorted(first state: ServiceState) -> [KnownService] {
        sorted {
            ($0.state == state ? 0 : 1, $0.id.label, $0.id.domain.target)
                < ($1.state == state ? 0 : 1, $1.id.label, $1.id.domain.target)
        }
    }
}

extension HogsContent.Services {
    /// The groups show so many rows before `Show … more`.
    private static let shortest = 5
    private static let notAvailable = "not available"
    private static let notSeen = "not seen yet"
    /// Lantern counts no run of Apple's: the Mac would give them.
    private static let notCounted = "not counted for Apple's services"

    /// Nothing before the services are read, or before it is known that they will not be.
    public init?(_ listing: ServiceListing, clock: ClockStyle = .system) {
        guard let services = listing.services else {
            guard listing.isNotGiven else { return nil }
            headline = Self.notAvailable
            isNotGiven = true
            isCrashLooping = false
            items = []
            return
        }
        isNotGiven = false
        headline = services.headline
        isCrashLooping = services.contains { $0.state == .crashLooping }

        var items: [HogsContent.ServiceItem] = []
        func add(_ service: KnownService) {
            let row = Self.row(service, listing, clock)
            items.append(.service(row))
            if row.isOpened { items.append(.detail(Self.opened(service, listing, clock))) }
        }
        // First those that are not well, with no title.
        let above = services.filter { $0.state.status != .ok }.sorted(first: .crashLooping)
        above.forEach(add)
        for owner in ServiceOwner.allCases {
            let count = services.count { $0.owner == owner }
            let listedAbove = above.count { $0.owner == owner }
            let note =
                listedAbove == 0
                ? (owner == .apple ? "none failing" : "")
                : listedAbove == count ? "listed above" : "\(listedAbove) listed above"
            let isUnfolded = count > 0 && (listing.unfolded[owner] ?? (owner != .apple))
            items.append(
                .group(
                    HogsContent.ServiceGroup(
                        owner: owner, title: owner.title, count: count, note: note,
                        isUnfolded: isUnfolded)))
            guard isUnfolded else { continue }
            let rest = services.filter { $0.owner == owner && $0.state.status == .ok }
                .sorted(first: .running)
            let isShort = !listing.long.contains(owner) && rest.count > Self.shortest
            rest.prefix(isShort ? Self.shortest : rest.count).forEach(add)
            if isShort {
                items.append(.more(owner, title: "Show \(rest.count - Self.shortest) more"))
            }
        }
        self.items = items
    }

    private static func row(
        _ service: KnownService, _ listing: ServiceListing, _ clock: ClockStyle
    ) -> HogsContent.ServiceRow {
        let runs: String
        if service.isApples {
            runs =
                listing.runsOfApples[service.id].map { $0.map(String.init) ?? notAvailable } ?? ""
        } else {
            runs = (service.counts?.runs ?? service.runs).map(String.init) ?? notAvailable
        }
        return HogsContent.ServiceRow(
            id: service.id, owner: service.owner, name: service.id.name, state: service.state,
            stateWords: service.state.words,
            since: clock.isSameDay(service.since, listing.now)
                ? clock.words(for: service.since)
                : clock.dayWords(for: service.since, seenFrom: listing.now),
            runs: runs, lastExit: service.lastExit.inColumn,
            isLastExitSoft: service.lastExit == .code(0), isOpened: listing.opened == service.id)
    }

    private static func opened(
        _ service: KnownService, _ listing: ServiceListing, _ clock: ClockStyle
    ) -> HogsContent.OpenedService {
        func short(_ text: String) -> String {
            text.replacing(listing.home + "/", with: "~/")
        }
        var command = service.arguments
        if let program = service.program {
            command = [program] + command.dropFirst()
        }
        let lastRun =
            service.counts?.lastRun.map { run in
                let day =
                    clock.isSameDay(run.at, listing.now)
                    ? "today" : clock.dayWords(for: run.at, seenFrom: listing.now)
                return "\(day) \(clock.words(for: run.at)), \(words(for: run.result))"
            } ?? notSeen + (unseenEnd(of: service).map { "; macOS says: \(words(for: $0))" } ?? "")
        let failed: String
        if service.isApples {
            failed = notCounted
        } else if let counts = service.counts, counts.seenRuns > 0 {
            let runs = counts.seenRuns == 1 ? "run" : "runs"
            let day = clock.dayWords(for: counts.firstSeen, seenFrom: listing.now)
            failed = "\(counts.failedRuns) of \(counts.seenRuns) \(runs) since \(day)"
        } else {
            failed = notSeen
        }
        return HogsContent.OpenedService(
            id: service.id,
            command: command.isEmpty ? notAvailable : short(command.joined(separator: " ")),
            definedIn: service.definition.map(short) ?? notAvailable, path: service.definition,
            starts: listing.starts ?? "", lastRun: lastRun, failed: failed,
            isCopied: listing.isCopied)
    }

    /// How macOS says that the last run ended, where Lantern saw no run: the detail says no less than the row. Of
    /// Apple's an exit code of 0 stands also where no run has ended.
    private static func unseenEnd(of service: KnownService) -> LastExit? {
        switch service.lastExit {
        case .never: nil
        case .code(0) where service.isApples: nil
        case .code, .signal: service.lastExit
        }
    }

    private static func words(for result: LastExit?) -> String {
        switch result {
        case nil: "still running"
        case .code(let code): "ended with exit code \(code)"
        case .signal(let signal): "ended by signal \(signal)"
        case .never: "ended"
        }
    }
}
