import Foundation

/// One run of a service that was seen.
public struct ServiceRun: Equatable, Sendable {
    /// The reading at which macOS's count had grown.
    public let at: Date
    /// How it ended. Nothing while it goes on.
    public internal(set) var result: LastExit?

    public init(at: Date, result: LastExit?) {
        self.at = at
        self.result = result
    }
}

/// What Lantern has counted of a service that is not Apple's. macOS keeps a count since the login alone, and no
/// count of the runs that failed (plan 04, D1).
public struct ServiceCounts: Equatable, Sendable {
    /// All its runs: macOS's count at the first sight, and what it has grown by since.
    public internal(set) var runs: Int
    /// The runs that Lantern saw end, and those of them that ended with an error.
    public internal(set) var seenRuns: Int
    public internal(set) var failedRuns: Int
    /// The day from which it counts.
    public let firstSeen: Date
    /// The newest run. Nothing when none was seen since the last one that ran.
    public internal(set) var lastRun: ServiceRun?

    public init(runs: Int, seenRuns: Int, failedRuns: Int, firstSeen: Date, lastRun: ServiceRun?) {
        self.runs = runs
        self.seenRuns = seenRuns
        self.failedRuns = failedRuns
        self.firstSeen = firstSeen
        self.lastRun = lastRun
    }
}

/// The counts of a service, with what macOS said when they were last taken. The record keeps both.
struct ServiceTally: Equatable {
    var counts: ServiceCounts
    /// macOS's count of runs.
    var reported: Int
    /// How many of those were over.
    var reportedEnded: Int

    init(counts: ServiceCounts, reported: Int, reportedEnded: Int) {
        self.counts = counts
        self.reported = reported
        self.reportedEnded = reportedEnded
    }

    /// The first sight: how the runs before it ended nobody knows, so they are in the count of runs alone.
    init(runs: Int, isRunning: Bool, at date: Date) {
        self.init(
            counts: ServiceCounts(
                runs: runs, seenRuns: 0, failedRuns: 0, firstSeen: date.wholeSecond, lastRun: nil),
            reported: runs, reportedEnded: Self.ended(of: runs, isRunning: isRunning))
    }

    private static func ended(of runs: Int, isRunning: Bool) -> Int {
        max(0, isRunning && runs > 0 ? runs - 1 : runs)
    }

    /// Takes what a print says now. `isSeen` is whether the reading before was a moment ago: then what has run since
    /// was seen (plan 04, D3). It takes nothing, and says so, when a count cannot be summed.
    @discardableResult
    mutating func take(
        runs: Int, isRunning: Bool, lastExit: LastExit, at date: Date, isSeen: Bool
    ) -> Bool {
        // A lower count is a new one, since a login: all of it is new.
        let isAnew = runs < reported
        let endedNow = Self.ended(of: runs, isRunning: isRunning)
        let endedBefore = isAnew ? 0 : reportedEnded
        let (growth, isGrowthTooMuch) = runs.subtractingReportingOverflow(isAnew ? 0 : reported)
        let (difference, isEndedTooMuch) = endedNow.subtractingReportingOverflow(endedBefore)
        let ended = max(0, difference)
        let (allRuns, areRunsTooMuch) = counts.runs.addingReportingOverflow(growth)
        let (seenRuns, areSeenTooMuch) = counts.seenRuns.addingReportingOverflow(ended)
        let (failedRuns, areFailedTooMuch) = counts.failedRuns.addingReportingOverflow(ended)
        guard !isGrowthTooMuch, !isEndedTooMuch, !areRunsTooMuch, !areSeenTooMuch, !areFailedTooMuch
        else { return false }

        // How a run ended that went on at the login, nobody knows.
        if isAnew, let last = counts.lastRun, last.result == nil { counts.lastRun = nil }
        reported = runs
        reportedEnded = max(endedNow, endedBefore)
        counts.runs = allRuns
        guard growth > 0 || ended > 0 else { return true }
        guard isSeen else {
            counts.lastRun = nil
            return true
        }
        // macOS says how the last one ended, and the others count as it did.
        counts.seenRuns = seenRuns
        if lastExit.isFailure { counts.failedRuns = failedRuns }
        if growth > 0 {
            counts.lastRun = ServiceRun(at: date.wholeSecond, result: isRunning ? nil : lastExit)
        } else if let last = counts.lastRun, last.result == nil {
            counts.lastRun?.result = lastExit
        }
        return true
    }
}
