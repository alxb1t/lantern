/// What the engine does by the clock.
enum Errand: CaseIterable {
    /// What the Mac runs on. It is read with each reading of the load, and more often with a screen open.
    case power
    case load
    case processes
    /// Writes a row, with a reading of the load and of the processes at its end.
    case record
    case services
    case health
}

/// When each errand is due, by the time that goes on while the Mac sleeps.
///
/// How long an errand rests depends on what the Mac runs on, on the load and on whether a screen is open. It counts
/// from the last time, so a change of these holds at once.
struct Schedule {
    var isOnMains = true
    var isBusy = false
    var isScreenOpen = false
    /// How far it gives way, for the engine costs too much.
    var givesWay: GivingWay?

    private var last: [Errand: Duration] = [:]
    /// When it began, or began anew. An errand that was not done since is due from then on.
    private var start = Duration.zero
    /// Whether it began anew after a gap: the errands that start tools then wait a moment.
    private var isAfterAGap = false
    /// When something was first done. Nothing before it.
    private var firstTick: Duration?

    init(start: Duration) {
        begin(at: start)
    }

    /// Begins anew after a sleep, or a time in which the engine was held up: as `begin`, but the services wait, and on
    /// battery the processes too (plan 12, D8), and the health when it is due by then. A Mac that is woken in the
    /// background may sleep again at once.
    mutating func beginAfterAGap(at start: Duration) {
        begin(at: start)
        isAfterAGap = true
    }

    /// Begins anew: the readings are due at once, and the first row a minute later. The health keeps its time: what it
    /// tells of holds for longer than a gap.
    mutating func begin(at start: Duration) {
        last = last.filter { $0.key == .health }
        last[.record] = start
        self.start = start
    }

    func interval(of errand: Errand) -> Duration {
        let least: Duration? =
            switch errand {
            case .services: givesWay?.services
            case .processes: givesWay?.processes
            case .power, .load, .record, .health: nil
            }
        return max(ownInterval(of: errand), least ?? .zero)
    }

    /// That of an engine that gives way to nothing.
    private func ownInterval(of errand: Errand) -> Duration {
        let minute = isOnMains ? Limits.minuteOnMains : Limits.minuteOnBattery
        switch errand {
        case .record: return minute
        case .services:
            return isOnMains ? Limits.servicesOnMains : Limits.servicesOnBattery
        case .health: return isOnMains ? Limits.healthOnMains : Limits.healthOnBattery
        case .power:
            // Also on battery, for the plug may go in: then the load is read as often.
            return isScreenOpen ? Limits.screenOpen : ownInterval(of: .load)
        case .load, .processes:
            // On battery a screen shows what was read last: section 8 gives it no more.
            if isOnMains && isScreenOpen { return Limits.screenOpen }
            // The load goes with the processes, so that the end of a busy time is seen as soon as it is there.
            return isBusy ? Limits.busy : minute
        }
    }

    /// When the next errand is due.
    var next: Duration {
        Errand.allCases.map(due).min() ?? .zero
    }

    /// What is due by now. It counts as done.
    mutating func take(at now: Duration) -> Set<Errand> {
        if firstTick == nil { firstTick = now }
        var taken = Set(Errand.allCases.filter { due($0) <= now })
        if taken.contains(.record) { taken.formUnion([.load, .processes]) }
        if taken.contains(.load) { taken.insert(.power) }
        for errand in taken {
            // One that comes a little late does not move those after it. One that comes much too late does.
            let due = due(errand)
            last[errand] = due <= now && now - due < interval(of: errand) ? due : now
        }
        return taken
    }

    private func due(_ errand: Errand) -> Duration {
        let due = last[errand].map { $0 + interval(of: errand) } ?? start + wait(before: errand)
        // The health keeps its time over a gap, which may have run out in it: its tools are as slow as any.
        guard errand == .health, isAfterAGap else { return due }
        return max(due, start + Limits.afterAWake)
    }

    /// How long after `start` an errand that was not done since is due.
    private func wait(before errand: Errand) -> Duration {
        switch errand {
        case .services: isAfterAGap ? Limits.afterAWake : .zero
        case .processes: isAfterAGap && !isOnMains ? Limits.afterAWake : .zero
        // It reads much, and the first tick falls in the seconds in which the app starts (plan 12, R3-10).
        case .health: max(.zero, (firstTick ?? start) + Limits.healthAfterStart - start)
        case .power, .load, .record: .zero
        }
    }
}
