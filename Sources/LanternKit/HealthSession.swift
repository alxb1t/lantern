import Foundation

extension Engine {
    /// The days that a trend can show: 52 weeks, today among them.
    private static var daysOfTrends: Int { HealthTrend.weeks * 7 }

    /// All that the Health view is made of. A record that cannot be read is as one without a history; that it cannot be
    /// is told when a row is written.
    public var healthHistory: HealthHistory {
        var history = HealthHistory(health: health, isAsked: isHealthAsked)
        do {
            let days = try healthTrend(days: Self.daysOfTrends)
            history.began = try record.healthBegan()
            history.days = days
        } catch {}
        return history
    }
}

extension Record {
    /// The first day that the table of the health has a row of.
    fileprivate func healthBegan() throws -> Day? {
        try database.rows("SELECT MIN(day) FROM health") { $0.int(0) }
            .first.flatMap { $0 == 0 ? nil : Day(number: $0) }
    }
}

/// The Health view for as long as the app lives: what it was told of the engine. It says what the view shows each time
/// that this is new.
@MainActor
public final class HealthSession {
    private let engine: Engine?
    private let clock: @MainActor () -> ClockStyle
    private let date: @MainActor () -> Date
    private let show: @MainActor (HealthContent) -> Void

    /// What the engine said last of the health.
    private var history: HealthHistory
    private var shown: HealthContent?
    /// When the content was built last: its words of days are those of that day.
    private var built: Date?

    public init(
        _ app: AppEngine, clock: @escaping @MainActor () -> ClockStyle = { .system },
        date: @escaping @MainActor () -> Date = { Date() },
        show: @escaping @MainActor (HealthContent) -> Void
    ) {
        engine = app.engine
        self.clock = clock
        self.date = date
        self.show = show
        history = Self.unknown(app.engine)
    }

    /// Lasts for as long as the Health view is seen, until its task is cancelled. The record is read when the health was,
    /// and the words of days turn over with whatever comes after midnight.
    public func follow() async {
        guard let engine else {
            if !Task.isCancelled { tell() }
            return
        }
        let changes = await engine.changes()
        await read(engine)
        for await change in changes {
            switch change {
            case .health: await read(engine)
            case .minute, .asleep, .load, .noData: turnOver()
            case .processes, .power, .services, .disk, .scan, .notRecorded, .givesWay: continue
            }
        }
    }

    /// The view is left, or the window closes: what was read is dropped, so that no old number is seen again.
    public func leave() {
        history = Self.unknown(engine)
        shown = nil
        built = nil
    }

    private static func unknown(_ engine: Engine?) -> HealthHistory {
        HealthHistory(isAsked: engine == nil)
    }

    private func read(_ engine: Engine) async {
        let new = await engine.healthHistory
        guard !Task.isCancelled else { return }
        history = new
        tell()
    }

    /// Says it anew when the day is another than the one it was said on.
    private func turnOver() {
        guard !Task.isCancelled, let built, !clock().isSameDay(built, date()) else { return }
        tell()
    }

    private func tell() {
        let now = date()
        built = now
        let content = HealthContent(history, now: now, clock: clock())
        guard content != shown else { return }
        shown = content
        show(content)
    }
}
