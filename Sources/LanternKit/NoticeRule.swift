import Foundation

// When the engine tells the user: the rules of `docs/design/SPEC.md`, section 6, with plan 07.
//
// What is to be told goes beside the round, for macOS may first ask the user, who may answer hours later. There is never
// more than one of a kind under way.

/// What the engine keeps of the notifications between two looks.
struct NoticeState {
    static let overloadName = "overload"

    /// What the engine can have under way to tell, and never more than once. It is waited for in this order.
    enum Telling: CaseIterable {
        case overload, health
    }

    /// Without one nothing is told, and nothing is marked as sent.
    var sender: (any NoticeSender)?
    /// When each was sent, by the name under which the record has it.
    var sent: [String: Date]
    /// When the last overload was told, by `Moment.elapsed`: below zero when an engine before this one told it.
    var overloadSent: Duration?
    /// The start of a level run that the record has shown to be of the told peak, so that it is asked once for a run.
    var runOfToldPeak: Duration?
    var underWay: [Telling: Task<Void, Never>] = [:]
    /// That of the overload: a test waits until it is there.
    var overload: Task<Void, Never>? { underWay[.overload] }

    /// With what the record has, for an engine that starts at this moment. A date that lies ahead, for the clock was set
    /// back, counts as now.
    init(sent: [String: Date], at start: Moment) {
        self.sent = sent
        overloadSent = sent[Self.overloadName].map {
            start.elapsed - .seconds(max(0, start.date.timeIntervalSince($0)))
        }
    }

    func cancel() {
        for task in underWay.values { task.cancel() }
    }
}

extension Engine {
    /// Has the engine tell the user from now on. The app calls it once, before the engine runs.
    public func sendNotices(through sender: any NoticeSender) {
        notices.sender = sender
    }

    /// Looks whether an overload is to be told, at the end of each round.
    func noticeOverload() {
        // A quit in the middle of the round: nothing is told any more.
        guard !Task.isCancelled, let sender = notices.sender else { return }
        goTelling(
            .overload, when: { overloadToTell(at: time.now) != nil },
            run: { await $0.tellOverload(through: sender) })
    }

    /// Has it go beside the round, when none of its kind is under way and there is something to tell: that is asked
    /// only then.
    private func goTelling(
        _ kind: NoticeState.Telling, when isDue: () -> Bool,
        run work: @escaping @Sendable (isolated Engine) async -> Void
    ) {
        guard notices.underWay[kind] == nil, isDue() else { return }
        notices.underWay[kind] = Task {
            await work(self)
            notices.underWay[kind] = nil
        }
    }

    private func tellOverload(through sender: any NoticeSender) async {
        // A second time when the user has just allowed them: with what there is to tell then.
        for _ in 0..<2 {
            guard let notice = overloadToTell(at: time.now) else { return }
            switch await sender.send(notice) {
            case .sent:
                let moment = time.now
                notices.overloadSent = moment.elapsed
                keepSent(NoticeState.overloadName, at: moment.date)
                return
            case .notSent: return
            case .lookAgain: continue
            }
        }
    }

    /// Nothing when no overload is to be told at this moment. The record is asked only when nothing else speaks against it:
    /// that is the dearest of these looks.
    private func overloadToTell(at moment: Moment) -> Notice? {
        // The switch is asked here too, and not by `Notifier` alone: while it is off, and after a told overload, each
        // round of a new peak would ask the record for its peaks, for a notice that nobody wants (plan 16, D9).
        guard settings.now.tellsOfOverload,
            let run = loadState.levelRun, run.level.isOverloaded,
            let load = loadState.lastLoad?.load,
            let dataEnds = loadState.dataEnds, moment.awake < dataEnds,
            // Asleep since the round began: what was read is not of now, and the next round counts anew.
            moment.asleep(since: lastTick) <= Limits.noSleep,
            moment.elapsed - run.start >= Limits.overloadIsTold
        else { return nil }
        if let sent = notices.overloadSent {
            guard moment.elapsed - sent >= Limits.betweenOverloadNotices,
                // Told since this run began: the same peak, whatever the clock on the wall was set to.
                sent < run.start, notices.runOfToldPeak != run.start
            else { return nil }
            if isOfThePeak(of: run, sent, at: moment) {
                notices.runOfToldPeak = run.start
                return nil
            }
        }
        return Notice(
            overload: load, lasted: moment.elapsed - run.start, heaviest: loadState.heaviest.first,
            stretch: DateInterval(start: run.began(by: moment), end: moment.date))
    }

    /// Whether this time, by `Moment.elapsed`, lies in the peak of the record that goes on with this run: a peak goes on
    /// over a short dip. Without such a peak in the record, as inside a row of 5 minutes, it begins with the run.
    private func isOfThePeak(of run: LevelRun, _ sent: Duration, at moment: Moment) -> Bool {
        let began = run.began(by: moment)
        let before = DateInterval(
            start: began - Limits.peakIsOver / .seconds(1), end: .distantFuture)
        let recorded = (try? peaks(in: before))?.first?.stretch.start
        let start = min(recorded ?? began, began)
        return moment.date - (moment.elapsed - sent) / .seconds(1) >= start
    }

    /// Looks whether a warning of the health is to be told, after each reading of it.
    func noticeHealth() {
        guard let sender = notices.sender else { return }
        forgetWhatIsWell()
        goTelling(
            .health, when: { warningToTell(but: []) != nil },
            run: { await $0.tellHealth(through: sender) })
    }

    private func tellHealth(through sender: any NoticeSender) async {
        var tried: Set<HealthWarning> = []
        var hasLookedAgain = false
        while !Task.isCancelled, let warning = warningToTell(but: tried) {
            switch await sender.send(Notice(warning, of: health)) {
            case .sent: keepSent(warning.rawValue, at: time.now.date)
            case .notSent: tried.insert(warning)
            case .lookAgain:
                if hasLookedAgain { tried.insert(warning) }
                hasLookedAgain = true
            }
        }
    }

    /// The first value that is at *warn* and was not told, but for these.
    private func warningToTell(but tried: Set<HealthWarning>) -> HealthWarning? {
        HealthWarning.allCases.first {
            health.warns($0) == true && notices.sent[$0.rawValue] == nil && !tried.contains($0)
        }
    }

    /// A value that is *ok* or *watch* again will be told when it next warns. One that cannot be read changes nothing.
    private func forgetWhatIsWell() {
        for warning in HealthWarning.allCases
        where health.warns(warning) == false && notices.sent[warning.rawValue] != nil {
            notices.sent[warning.rawValue] = nil
            tryToWrite { try record.forgetNotice(warning.rawValue) }
        }
    }

    /// The engine knows it also when it cannot be written.
    private func keepSent(_ name: String, at date: Date) {
        notices.sent[name] = date
        tryToWrite { try record.keepNotice(name, sent: date) }
    }
}

extension Health {
    /// Whether this value is at *warn*. Nothing when it cannot be read.
    fileprivate func warns(_ warning: HealthWarning) -> Bool? {
        switch warning {
        case .battery: battery?.value.warns
        case .selfTest: drive?.value.selfTestWarns
        case .wear: drive?.value.wearWarns
        case .heat: heat?.value.warns
        case .memory: memory?.value.warns
        }
    }
}
