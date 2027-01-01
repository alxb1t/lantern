import Foundation

/// A service with its state, by what was seen of it until now.
public struct KnownService: Equatable, Identifiable, Sendable {
    public let id: ServiceID
    public let state: ServiceState
    /// When it was first seen in that state, without a break since. macOS does not say when it entered it.
    public let since: Date
    /// Of Apple's, exit code 0 also when no run has ended yet.
    public let lastExit: LastExit
    /// How often it was started, by macOS's own count, which begins at the login or at the start of the Mac. Nothing
    /// for Apple's, whose count is not read.
    public let runs: Int?
    /// What Lantern has counted of its runs. Nothing for Apple's, and until a print has given its count.
    public let counts: ServiceCounts?
    public let owner: ServiceOwner
    public let program: String?
    /// The program's arguments, the first of which is its own name.
    public let arguments: [String]
    /// The file that defines it. Nothing for most of Apple's.
    public internal(set) var definition: String?

    public var isApples: Bool { owner == .apple }

    var isPrinted: Bool { Service.isPrinted([id.label, program ?? ""] + arguments) }

    public init(
        id: ServiceID, state: ServiceState, since: Date, lastExit: LastExit, runs: Int? = nil,
        counts: ServiceCounts? = nil, owner: ServiceOwner, program: String? = nil,
        arguments: [String] = [], definition: String? = nil
    ) {
        self.id = id
        self.state = state
        self.since = since
        self.lastExit = lastExit
        self.runs = runs
        self.counts = counts
        self.owner = owner
        self.program = program
        self.arguments = arguments
        self.definition = definition
    }
}

/// A service that is in another state since this time, or gone.
struct ServiceChange {
    let id: ServiceID
    /// Nothing when it is gone.
    let state: ServiceState?
    let since: Date
}

/// Follows the services from one reading to the next: their states and since when, and the starts that failed.
///
/// macOS gives a count of runs, and no time. So a failed start is known by its count having grown since the reading
/// before, and it counts as one of the time of its reading.
struct KnownServices {
    private struct Follow {
        var known: KnownService
        /// How many runs have ended, by the last print, and when that was. Nothing before a print since a gap: what has
        /// ended in the gap did so at no known time.
        var ended: (runs: Int, at: Duration)?
        /// When its count was last given. It stays over a gap: the time of a sleep is none of waking time.
        var countedAt: Duration?
        /// The last process that it was seen with.
        var processID: Int32?
        var failedStarts: [(count: Int, at: Duration)] = []
        /// Nobody saw it since a gap: nor is it known when a new process came.
        var hasGap = false
    }
    private var follows: [ServiceID: Follow] = [:]
    /// The newest change of each service, as the record has it, or is to have it.
    private var changes: [ServiceID: ServiceChange]
    /// The counts of each service that had one, as the record has them, or is to have them.
    private var tallies: [ServiceID: ServiceTally]
    /// When this engine last looked at each domain, in waking time.
    private var lookedAtSystem: Duration?
    private var lookedAtUser: Duration?
    /// Until when an earlier engine was at work.
    private let lastSeen: Date?

    /// Goes on from the changes and the counts in the record.
    init(changes: [ServiceChange], tallies: [ServiceID: ServiceTally] = [:], lastSeen: Date?) {
        self.tallies = tallies
        self.changes = Dictionary(changes.map { ($0.id, $0) }) { $1 }
        self.lastSeen = lastSeen
    }

    /// How many are not well, as of the last reading.
    private(set) var unwell = UnwellServices()
    /// The worst state of any. Nothing when there is no service.
    var worst: Status? { follows.isEmpty ? nil : unwell.status }
    /// `all`, once somebody asked for it, until a service changes.
    private var sorted: [KnownService]?

    /// By label. There are some thousand of them, so they are sorted for who wants the list, and for nothing that is
    /// asked at each tick (plan 12, row 6).
    var all: [KnownService] {
        mutating get {
            let all = sorted ?? Self.byLabel(follows.values.map(\.known))
            sorted = all
            return all
        }
    }

    func service(_ id: ServiceID) -> KnownService? { follows[id]?.known }

    private static func byLabel(_ services: [KnownService]) -> [KnownService] {
        services.sorted {
            ($0.id.label, $0.id.domain.target) < ($1.id.label, $1.id.domain.target)
        }
    }

    mutating func note(definition: String, of id: ServiceID) {
        follows[id]?.known.definition = definition
        sorted = nil
    }

    /// Nobody was there for a while.
    mutating func noticeGap() {
        for id in follows.keys {
            follows[id]?.hasGap = true
            follows[id]?.ended = nil
        }
    }

    /// Takes a reading. Gives the changes and the counts for the record, and the services to tell of: those in another state than at
    /// the reading before, and those seen for the first time that are not well. No list at all when nothing is new.
    mutating func take(_ list: ServiceList, at moment: Moment) -> (
        changes: [ServiceChange], tallies: [ServiceID: ServiceTally], toTell: [KnownService]?
    ) {
        var new: [ServiceChange] = []
        var counted: [ServiceID: ServiceTally] = [:]
        var isNew = false
        var toTell: Set<ServiceID> = []
        var seen: Set<ServiceID> = []
        for entry in (list.user ?? []) + (list.system ?? []) {
            let id = entry.service.id
            guard seen.insert(id).inserted else { continue }
            let follow = follows[id]
            let failedStarts = failedStarts(of: entry, after: follow, at: moment)
            let state = ServiceState(
                processID: entry.service.processID, lastExit: entry.service.lastExit,
                failedStarts: failedStarts.reduce(0) { sum, start in
                    let (more, isTooMuch) = sum.addingReportingOverflow(start.count)
                    return isTooMuch ? .max : more
                })
            if count(entry, after: follow, at: moment) { counted[id] = tallies[id] }
            if changes[id]?.state != state {
                new.append(ServiceChange(id: id, state: state, since: moment.date.wholeSecond))
                changes[id] = new.last
            }
            let known = KnownService(
                entry, state: state, since: changes[id]?.since ?? moment.date,
                before: follow?.known, counts: tallies[id]?.counts)
            if follow?.known != known { isNew = true }
            if follow.map({ $0.known.state != state }) ?? (state.status != .ok) {
                toTell.insert(id)
            }
            follows[id] = Follow(
                known: known,
                ended: entry.detail?.endedRuns.map { ($0, moment.awake) } ?? follow?.ended,
                countedAt: entry.detail?.runs == nil ? follow?.countedAt : moment.awake,
                processID: entry.service.processID ?? follow?.processID, failedStarts: failedStarts)
        }
        if list.system != nil { lookedAtSystem = moment.awake }
        if list.user != nil { lookedAtUser = moment.awake }
        for (id, change) in changes where change.state != nil && !seen.contains(id) {
            guard (id.domain == .system ? list.system : list.user) != nil else { continue }
            new.append(ServiceChange(id: id, state: nil, since: moment.date.wholeSecond))
            changes[id] = new.last
            if follows.removeValue(forKey: id) != nil { isNew = true }
        }
        guard isNew else { return (new, counted, nil) }
        sorted = nil
        unwell = UnwellServices(follows.values.lazy.map(\.known))
        return (new, counted, Self.byLabel(toTell.compactMap { service($0) }))
    }

    /// Takes the count of a print. Says whether the counts are new to the record.
    private mutating func count(
        _ entry: ServiceList.Entry, after last: Follow?, at moment: Moment
    ) -> Bool {
        guard !entry.isApples, let detail = entry.detail, let runs = detail.runs else {
            return false
        }
        let id = entry.service.id
        let isRunning = detail.state == "running"
        // Of one that was gone for so long that its history is, nothing is left.
        if let change = changes[id], change.state == nil,
            moment.date.timeIntervalSince(change.since) > Limits.rowsAreKept / .seconds(1)
        {
            tallies[id] = nil
        }
        guard var tally = tallies[id] else {
            tallies[id] = ServiceTally(runs: runs, isRunning: isRunning, at: moment.date)
            return true
        }
        // One that was gone and is back was looked for at the last reading. An engine that has just begun goes by
        // when an earlier one was last at work.
        let looked = id.domain == .system ? lookedAtSystem : lookedAtUser
        let isSeen =
            if let countedAt = last == nil ? looked : last?.countedAt {
                moment.awake - countedAt <= Limits.crashLoopTime
            } else {
                lastSeen.map {
                    abs(moment.date.timeIntervalSince($0)) <= Limits.crashLoopTime / .seconds(1)
                } ?? false
            }
        let isTaken = tally.take(
            runs: runs, isRunning: isRunning,
            lastExit: detail.lastExit ?? entry.service.lastExit, at: moment.date, isSeen: isSeen)
        // Counts that cannot be summed are those of a damaged record: they begin anew.
        if !isTaken { tally = ServiceTally(runs: runs, isRunning: isRunning, at: moment.date) }
        guard tally != tallies[id] else { return false }
        tallies[id] = tally
        return true
    }

    /// Those of the last ten minutes, with those that are new. The time goes on only while the Mac is awake.
    private func failedStarts(
        of entry: ServiceList.Entry, after last: Follow?, at moment: Moment
    ) -> [(count: Int, at: Duration)] {
        guard let last else {
            return isStillLooping(entry.service, at: moment)
                ? [(Limits.crashLoop, moment.awake)] : []
        }
        var starts = last.failedStarts
        let count = newFailedStarts(of: entry, after: last, at: moment)
        if count > 0 { starts.append((count, moment.awake)) }
        return starts.filter { moment.awake - $0.at < Limits.crashLoopTime }
    }

    private func newFailedStarts(
        of entry: ServiceList.Entry, after last: Follow, at moment: Moment
    ) -> Int {
        if let ended = entry.detail?.endedRuns, let before = last.ended {
            // A lower count is a new one, that began at a time nobody knows. After prints that failed, the runs may
            // lie further apart than ten minutes.
            // A print that does not say how the run ended hides nothing: macOS's own list says it too.
            let lastExit = entry.detail?.lastExit ?? entry.service.lastExit
            guard lastExit.isFailure, ended > before.runs,
                moment.awake - before.at <= Limits.crashLoopTime
            else { return 0 }
            let (more, isTooMuch) = ended.subtractingReportingOverflow(before.runs)
            return isTooMuch ? 0 : more
        }
        // Without a count, a new process after a failed exit is a failed start.
        guard !last.hasGap, entry.detail?.runs == nil, last.ended == nil,
            entry.service.lastExit.isFailure,
            let process = entry.service.processID, process != last.processID
        else { return 0 }
        return 1
    }

    /// An engine that has just begun saw no failed start. A service that was in a crash loop a moment ago is so for
    /// ten minutes more: they show whether it goes on.
    private func isStillLooping(_ service: Service, at moment: Moment) -> Bool {
        guard changes[service.id]?.state == .crashLooping, service.lastExit.isFailure, let lastSeen
        else { return false }
        return moment.date.timeIntervalSince(lastSeen) < Limits.crashLoopTime / .seconds(1)
    }
}

extension ServiceDetail {
    /// The runs that are over. One that goes on is a start too, and nobody can say how it ends.
    fileprivate var endedRuns: Int? {
        guard let runs, state == "running" else { return runs }
        let (ended, isTooMuch) = runs.subtractingReportingOverflow(1)
        return isTooMuch ? nil : ended
    }
}

extension KnownService {
    /// What a print did not give this time is that of the time before.
    fileprivate init(
        _ entry: ServiceList.Entry, state: ServiceState, since: Date, before: KnownService?,
        counts: ServiceCounts?
    ) {
        let service = entry.service
        let hasNeverEnded = entry.detail?.lastExit == .never && service.lastExit == .code(0)
        let lastExit: LastExit = hasNeverEnded ? .never : service.lastExit
        // Of Apple's nothing is counted.
        let runs: Int? = entry.isApples ? nil : entry.detail?.runs ?? before?.runs
        let counted: ServiceCounts? = entry.isApples ? nil : counts
        let program: String? = service.program ?? entry.detail?.program
        let definition: String? = entry.detail?.definition ?? before?.definition
        self.init(
            id: service.id, state: state, since: since, lastExit: lastExit, runs: runs,
            counts: counted, owner: entry.owner, program: program, arguments: service.arguments,
            definition: definition)
    }
}
