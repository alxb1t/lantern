import Foundation

/// A time in which each reading of the load gave one level, up to now.
struct LevelRun: Equatable {
    let level: LoadLevel
    /// When it was first read, by `Moment.elapsed`. Below zero when an engine before this one read it.
    let start: Duration

    /// The same by the clock on the wall, as it is set at this moment.
    func began(by moment: Moment) -> Date {
        (moment.date - (moment.elapsed - start) / .seconds(1)).wholeSecond
    }
}
