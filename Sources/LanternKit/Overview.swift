import Foundation

/// What was read last of all four views, at one moment: for the popover.
public struct Overview: Equatable, Sendable {
    /// Nothing when there is no data.
    public var now: Now?
    /// The rows of the last hour, the oldest first. Nothing until ten minutes have been recorded.
    public var lastHour: [Minute]?
    public var disk: Answer<Disk>
    public var services: Answer<UnwellServices>
    public var health: Answer<Health>
    /// Nothing when all is well with the app's own work.
    public var trouble: Trouble?

    /// Without a word, all is as before the first reading.
    public init(
        now: Now? = nil, lastHour: [Minute]? = nil, disk: Answer<Disk> = .notReadYet,
        services: Answer<UnwellServices> = .notReadYet, health: Answer<Health> = .notReadYet,
        trouble: Trouble? = nil
    ) {
        self.now = now
        self.lastHour = lastHour
        self.disk = disk
        self.services = services
        self.health = health
        self.trouble = trouble
    }

    /// The worst state inside a view. Nothing when nothing is known of it: without data that is so of all.
    func status(of view: Topic) -> Status? {
        guard let now else { return nil }
        return switch view {
        case .load: now.load.level.status
        case .hogs: services.value?.status
        case .disk: disk.value?.status
        case .health: health.value?.worstStatus
        }
    }
}

/// A value, or why there is none.
public enum Answer<Value: Equatable & Sendable>: Equatable, Sendable {
    /// The Mac was not asked yet, or has not answered.
    case notReadYet
    /// The Mac does not give it.
    case notAvailable
    case read(Value)

    init(_ value: Value?, isAsked: Bool) {
        self = value.map(Answer.read) ?? (isAsked ? .notAvailable : .notReadYet)
    }

    var value: Value? {
        if case .read(let value) = self { value } else { nil }
    }
}

/// How many services are not well, by the two ways not to be.
public struct UnwellServices: Equatable, Sendable {
    public let failing: Int
    public let crashLooping: Int

    public init(failing: Int = 0, crashLooping: Int = 0) {
        self.failing = failing
        self.crashLooping = crashLooping
    }

    init(_ services: some Sequence<KnownService>) {
        failing = services.count { $0.state == .failing }
        crashLooping = services.count { $0.state == .crashLooping }
    }

    public var status: Status {
        crashLooping > 0
            ? ServiceState.crashLooping.status : failing > 0 ? ServiceState.failing.status : .ok
    }
}

extension Engine {
    public var overview: Overview {
        overview(withLastHour: true)
    }

    /// The window shows nothing of the last hour: without it, no row is asked of the record (plan 12, row 10).
    func overview(withLastHour: Bool) -> Overview {
        Overview(
            now: now, lastHour: withLastHour ? lastHour : nil,
            disk: Answer(health.disk?.value, isAsked: isHealthAsked),
            services: Answer(unwellServices, isAsked: areServicesAsked),
            health: healthAnswer, trouble: isMinuteLost ? .minuteNotRecorded : nil)
    }

    /// The health is told by its worst value. While some may still come, a value that is well is not known to be that.
    private var healthAnswer: Answer<Health> {
        let isKnown = health.worstStatus.map { isHealthAsked || $0 > .ok } ?? false
        return Answer(isKnown ? health : nil, isAsked: isHealthAsked)
    }

    /// A record that cannot be read is told of when a row is written. Here it is as one without a history.
    private var lastHour: [Minute]? {
        guard let rows = try? minutes(over: .hour), let began = try? historyBegan() else {
            return nil
        }
        let recorded = rows.reduce(0) { $0 + $1.end.timeIntervalSince($1.start) }
        let isOlder = rows.first.map { began < $0.start } ?? true
        return isOlder || recorded >= Limits.shortestHistory / .seconds(1) ? rows : nil
    }
}
