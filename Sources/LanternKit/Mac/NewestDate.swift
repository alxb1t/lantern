import Foundation

/// The newest of the dates of files that is not later than now. A date in the future is left out: one file from a bad
/// archive would else count as used today, at every scan and for good.
struct NewestDate {
    /// In whole seconds since 1970.
    private var newest: Int?
    /// A date in the future was left out.
    private var isAhead = false

    mutating func add(_ seconds: Int, now: Int) {
        if seconds > now {
            isAhead = true
        } else {
            newest = max(newest ?? seconds, seconds)
        }
    }

    mutating func add(_ other: NewestDate) {
        isAhead = isAhead || other.isAhead
        if let seconds = other.newest { newest = max(newest ?? seconds, seconds) }
    }

    /// Nothing when no date was added. When all of them lie in the future, it is now: there are files all the same.
    func date(asOf now: Date) -> Date? {
        newest.map { Date(timeIntervalSince1970: TimeInterval($0)) } ?? (isAhead ? now : nil)
    }
}
