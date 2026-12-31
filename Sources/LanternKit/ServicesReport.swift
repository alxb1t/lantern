import Foundation

extension Mac {
    /// The services of this Mac, read once, as text: how many there are, the three groups with their counts, and each
    /// one that fails. Nothing is written. Who failed again and again only an engine can tell, which reads more than
    /// once.
    ///
    /// The run counts of Apple's are read when they are asked for, one after the other, and timed: they take long.
    public func servicesReport(
        clock: ClockStyle, withRunsOfApples: Bool = false,
        timedBy timer: some Clock<Duration> = ContinuousClock()
    ) -> String {
        // One reading is all there is: it checks every label of Apple's, or the groups would count by the labels.
        guard let list = ServiceListReader(self, checksAtAReading: .max).read().value else {
            return "The services are not available"
        }
        var known = KnownServices(changes: [], lastSeen: nil)
        let now = Moment(date: Date(), elapsed: .zero, awake: .zero)
        _ = known.take(list, at: now)
        let services = known.all

        let width = ServiceOwner.allCases.map(\.title.count).max() ?? 0
        let groups = ServiceOwner.allCases.map { owner in
            "\(owner.title.padded(to: width))  \(services.count { $0.owner == owner })"
        }
        var parts = [services.headline, groups.joined(separator: "\n")]
        let failing = services.filter { $0.state.status != .ok }
        if !failing.isEmpty { parts.append(lines(of: failing, clock: clock)) }
        if withRunsOfApples { parts.append(runsOfApples(in: services, timedBy: timer)) }
        return parts.joined(separator: "\n\n")
    }

    private func lines(of failing: [KnownService], clock: ClockStyle) -> String {
        let labels = failing.map(\.id.label.count).max() ?? 0
        let exits = failing.map(\.lastExit.inColumn.count).max() ?? 0
        let groups = failing.map(\.owner.title.count).max() ?? 0
        return failing.map { service in
            let rule = OwnerRule(home: home)
            let definition = service.definition.flatMap { path in
                rule.isGuarded(path) ? nil : definitions.read(path).value
            }
            return [
                service.id.label.padded(to: labels),
                service.state.words,
                service.owner.title.padded(to: groups),
                "last exit \(service.lastExit.inColumn.padded(to: exits))",
                definition?.startsInWords(clock, service.id.domain) ?? "not available",
            ].joined(separator: "  ")
        }.joined(separator: "\n")
    }

    private func runsOfApples(
        in services: [KnownService], timedBy timer: some Clock<Duration>
    ) -> String {
        let apples = services.filter { $0.isApples && $0.isPrinted }
        var read = 0
        let start = timer.now
        for service in apples
        where serviceDetail.read(service.id.label, in: service.id.domain).value?.runs != nil {
            read += 1
        }
        let seconds = start.duration(to: timer.now) / .seconds(1)
        return "Apple's run counts: \(read) of \(apples.count) read in "
            + String(format: "%.1f s", seconds)
    }
}
