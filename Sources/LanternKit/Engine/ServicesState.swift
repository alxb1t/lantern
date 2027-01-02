/// What the engine keeps of the services between two readings.
struct ServicesState {
    var known: KnownServices
    /// Whether the services were read at least once.
    private(set) var isRead = false
    /// Whether an answer has come by now, be it that the Mac does not give them.
    private(set) var isAsked = false
    /// The newest changes that could not be written yet.
    private(set) var unwritten: [ServiceID: ServiceChange] = [:]
    private(set) var unwrittenTallies: [ServiceID: ServiceTally] = [:]

    init(known: KnownServices) { self.known = known }

    /// The Mac does not give them. Says yes when that is the first answer.
    mutating func noteRefused() -> Bool {
        defer { isAsked = true }
        return !isAsked
    }

    /// Takes a reading in. Gives the services that are to be told, when something of them is new.
    mutating func take(_ list: ServiceList, at moment: Moment) -> [KnownService]? {
        let (changes, tallies, toTell) = known.take(list, at: moment)
        isRead = true
        isAsked = true
        for change in changes { unwritten[change.id] = change }
        unwrittenTallies.merge(tallies) { $1 }
        return toTell
    }

    /// The record has all now.
    mutating func noteWritten() {
        unwritten = [:]
        unwrittenTallies = [:]
    }
}
