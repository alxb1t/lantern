import Foundation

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

extension Engine {
    /// Whether any view is at *warn*, by the one rule of the popover and the window (plan 12, row 18): without data no
    /// view has a state. The last hour is not in it, so no row is asked of the record.
    var hasWarning: Bool {
        let overview = overview(withLastHour: false)
        return Topic.allCases.contains { overview.status(of: $0) == .warn }
    }
}
