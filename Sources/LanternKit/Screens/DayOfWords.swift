import Foundation

/// The day on which a view said its words last: words of days and ages are those of that day, and turn over with
/// whatever comes after midnight.
@MainActor
final class DayOfWords {
    private let clock: @MainActor () -> ClockStyle
    private let date: @MainActor () -> Date
    private var said: Date?

    init(clock: @escaping @MainActor () -> ClockStyle, date: @escaping @MainActor () -> Date) {
        self.clock = clock
        self.date = date
    }

    /// The moment of words that are said now.
    func now() -> Date {
        let now = date()
        said = now
        return now
    }

    func forget() { said = nil }

    /// Says them anew when the day is another than the one they were said on. Not for a following that is cancelled.
    func turnOver(_ sayAnew: () -> Void) {
        guard !Task.isCancelled, let said, !clock().isSameDay(said, date()) else { return }
        sayAnew()
    }
}
