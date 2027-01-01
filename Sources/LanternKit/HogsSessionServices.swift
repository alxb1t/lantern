import Foundation

/// What is done in the list of services.
public enum HogsStep: Equatable, Sendable {
    /// A click on it, or Return with the keyboard at it.
    case press(ServiceStop)
    /// Escape: what is opened is folded.
    case fold
    /// The view says that the row of this service is on screen now, or no longer is.
    case inSight(ServiceID)
    case outOfSight(ServiceID)
}

extension HogsSession {
    public func take(_ step: HogsStep) {
        switch step {
        case .press(.service(let id)):
            if listing.opened == id { fold() } else { open(id) }
        case .press(.finder(let id)):
            if let path = path(of: id) { actions?.showInFinder(path) }
        case .press(.copy(let id)):
            if let path = path(of: id) { copy(path) }
        case .press(.group(let owner)):
            let isUnfolded = listed?.items.contains {
                if case .group(let group) = $0 {
                    group.owner == owner && group.isUnfolded
                } else {
                    false
                }
            }
            listing.unfolded[owner] = isUnfolded != true
        case .press(.more(let owner)):
            listing.long.insert(owner)
        case .fold:
            fold()
        case .inSight(let id):
            if !inSight.contains(id) { inSight.append(id) }
            // Nothing of what is shown changes with that.
            return readRuns()
        case .outOfSight(let id):
            inSight.removeAll { $0 == id }
            return
        }
        tell()
        readRuns()
    }

    /// The path of the opened one, when it is this one.
    private func path(of id: ServiceID) -> String? {
        listing.opened == id ? listing.services?.first { $0.id == id }?.definition : nil
    }

    private func fold() {
        listing.opened = nil
        listing.starts = nil
        listing.isCopied = false
        openings += 1
    }

    /// Opens it, and asks for its file: *Starts* is there with the answer.
    private func open(_ id: ServiceID) {
        fold()
        listing.opened = id
        guard let engine else {
            listing.starts = "not available"
            return
        }
        let number = openings
        // One after the other: the engine gives nothing while the question before is not answered.
        let before = asking
        asking = Task { [weak self] in
            await before?.value
            guard number == self?.openings else { return }
            let definition = await engine.definition(of: id)
            // Of Apple's the file is known only now.
            let services = await engine.services
            guard let self, number == openings else { return }
            listing.services = services
            listing.starts = definition?.startsInWords(clock(), id.domain) ?? "not available"
            tell()
        }
    }

    /// The button reads `Copied` for 2 seconds.
    private func copy(_ path: String) {
        actions?.copyPath(path)
        if actions != nil { announce(Announcement.pathCopied) }
        listing.isCopied = true
        copies += 1
        let number = copies
        pausing[number] = Task { [weak self, pause] in
            await pause(.seconds(2))
            self?.pausing[number] = nil
            guard let self, number == copies else { return }
            listing.isCopied = false
            tell()
        }
    }

    /// For the tests: waits until the pause of this copy, the first being 1, is over.
    func copied(_ number: Int) async {
        await pausing[number]?.value
    }

    /// Reads the run counts of those of Apple's that are on screen and were not asked for, one after the other, in the
    /// order in which they came into sight (plan 12, R3-9). A thousand rows can be in the list.
    func readRuns() {
        guard reading == nil, let engine, nextOfApples() != nil else { return }
        let before = readBefore
        reading = Task { [weak self] in
            await before?.value
            while !Task.isCancelled, self?.nextOfApples() != nil {
                // The print before may still be out, for it was late: the engine would ask nothing now, and this row
                // would pass for one that gave nothing. The list may be another one once it has come.
                await engine.runsAreFree()
                guard !Task.isCancelled, let id = self?.nextOfApples() else { break }
                // A reading that has begun is waited for, also when the view is left meanwhile.
                let detail = await Task { await engine.runs(of: id) }.value
                guard !Task.isCancelled else { return }
                // One that could not be printed is not asked for again while the list stays open.
                guard let detail else {
                    self?.unread.insert(id)
                    continue
                }
                self?.listing.runsOfApples.updateValue(detail.runs, forKey: id)
                self?.tellSoon()
            }
            guard !Task.isCancelled else { return }
            self?.reading = nil
            self?.tell()
        }
    }

    func stopReading() {
        guard let reading else { return }
        reading.cancel()
        readBefore = reading
        self.reading = nil
    }

    /// The next one of which the runs are to be read: on screen, in the list and of Apple's. Nothing while the view or the
    /// list is not seen.
    private func nextOfApples() -> ServiceID? {
        guard isSeen, list == .services else { return nil }
        return inSight.first {
            listedApples.contains($0) && !unread.contains($0)
                && listing.runsOfApples.index(forKey: $0) == nil
        }
    }
}
