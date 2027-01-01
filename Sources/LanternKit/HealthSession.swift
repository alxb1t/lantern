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

/// The Health view for as long as the app lives: what it was told of the engine. It says what the view shows each time
/// that this is new.
@MainActor
public final class HealthSession {
    private let engine: Engine?
    private let clock: @MainActor () -> ClockStyle
    private let show: @MainActor (HealthContent) -> Void

    /// What the engine said last of the health.
    private var history = HealthHistory()
    private var shown: HealthContent?
    /// When the content was built last.
    private let day: DayOfWords

    public init(
        _ app: AppEngine, clock: @escaping @MainActor () -> ClockStyle = { .system },
        date: @escaping @MainActor () -> Date = { Date() },
        show: @escaping @MainActor (HealthContent) -> Void
    ) {
        engine = app.engine
        self.clock = clock
        day = DayOfWords(clock: clock, date: date)
        self.show = show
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
            case .minute, .asleep, .load, .noData: day.turnOver { tell() }
            case .processes, .power, .services, .disk, .scan, .notRecorded, .givesWay: continue
            }
        }
    }

    /// The view is left, or the window closes: what was read is dropped, so that no old number is seen again.
    public func leave() {
        history = HealthHistory()
        shown = nil
        day.forget()
    }

    private func read(_ engine: Engine) async {
        let new = await engine.healthHistory
        guard !Task.isCancelled else { return }
        history = new
        tell()
    }

    private func tell() {
        let now = day.now()
        let content = HealthContent(history, now: now, clock: clock())
        guard content != shown else { return }
        shown = content
        show(content)
    }
}
