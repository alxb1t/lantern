import Foundation

/// What the engine keeps of the disk between two questions.
struct ScanState {
    /// The last full scan.
    var last: DiskScan?
    /// Nothing while no scan runs.
    var progress: ScanProgress?
    /// The scan that is at work.
    var task: Task<Void, Never>?
    /// The reading of the refused places that is at work.
    var again: Task<Void, Never>?
    /// When the last daily scan of this engine began, by `Moment.elapsed`.
    var lastDaily: Duration?
    /// The engine ends: what it starts now, nobody would cut off.
    var isEnding = false
}

/// What a screen shows of the disk: its state, and its figures in words. A block more or less changes none of them
/// (plan 12, row 10).
struct ShownDisk: Equatable, Sendable {
    let status: Status
    /// Free, used and all.
    let figures: [String]

    init(_ disk: Disk) {
        status = disk.status
        figures = [disk.freeBytes, max(0, disk.bytes - disk.freeBytes), disk.bytes]
            .map(BytesInWords.onDisk)
    }
}

/// The scan of the disk. None of it holds up the round.
extension Engine {
    /// All that is known of the disk.
    public var diskState: DiskState {
        DiskState(
            disk: Answer(health.disk?.value, isAsked: isHealthAsked),
            codeFolders: settings.now.codeFolders ?? [],
            last: scanState.last, progress: scanState.progress)
    }

    /// Scans the disk: the known places, one after the other, and then the code folders. It returns at once, and
    /// `diskState` says how far it is. While a scan runs it does nothing. A reading of the refused places that is at
    /// work ends. An engine that ends starts none.
    @discardableResult
    public func scan() -> Bool {
        guard scanState.task == nil, !scanState.isEnding else { return false }
        // One place at a time: the reading of the refused places ends at its next question. This scan reads them anyway.
        scanState.again?.cancel()
        lookForCodeFolders()
        // In the order in which the view shows them, so that they change from the top on.
        let order = DiskContent.order(last: scanState.last, progress: nil)
        let folders = settings.now.codeFolders ?? []
        let steps = scanRun.steps(
            places: order.map { ($0, $0.path(in: home)) }, codeFolders: folders)
        let start = time.now.date.wholeSecond
        scanState.progress = ScanProgress(order: order, reading: order.first)
        tell(.scan)
        scanState.task = Task {
            await follow(steps, from: start, reading: folders)
            scanState.task = nil
        }
        return true
    }

    /// Scans as `scan()` does, and returns when that scan is over: whether this call started one and the app did not
    /// end meanwhile, which cuts it off.
    func scanToItsEnd() async -> Bool {
        guard scan() else { return false }
        await scanEnded()
        return !scanState.isEnding
    }

    /// Returns when the scan that runs is over, and at once when none does.
    func scanEnded() async {
        await scanState.task?.value
    }

    /// Whether the last full scan was refused a place.
    var hasRefusedPlaces: Bool {
        scanState.last?.places.values.contains { $0.answer == .notAllowed } ?? false
    }

    /// Reads the places that the last full scan was refused once more, for the user may have allowed them since (plan 05,
    /// D14). The answers go into that scan and into the record. While a scan runs, or the last such reading, it does
    /// nothing, and so it does in an engine that ends.
    public func readRefusedAgain() async {
        guard !scanState.isEnding, scanState.task == nil, scanState.again == nil,
            let last = scanState.last
        else { return }
        let places = KnownPlace.allCases.filter { last.places[$0]?.answer == .notAllowed }
        guard !places.isEmpty else { return }
        let steps = scanRun.steps(
            places: places.map { ($0, $0.path(in: home)) }, codeFolders: nil)
        let again = Task {
            await take(steps, into: last.start)
            scanState.again = nil
        }
        scanState.again = again
        await again.value
    }

    /// Puts each answer into the scan that began then. A newer one, which may have come meanwhile, knows better: an
    /// answer that was on its way as the reading was cut off can still come.
    func take(_ steps: AsyncStream<ScanStep>, into start: Date) async {
        for await step in steps {
            guard case .place(let place, let answer) = step, var last = scanState.last,
                last.start == start
            else { break }
            last.places[place] = PlaceReading(answer, date: time.now.date.wholeSecond)
            keep(last)
        }
    }

    /// Starts the daily scan, when it is due: a day after the start of the last full one, by the clock on the wall, or
    /// when that start lies in the future, for somebody set the clock. Without a scan before, none is due: the first
    /// waits for a click.
    func scanIfDue(at moment: Moment) {
        guard scanState.task == nil, let last = scanState.last else { return }
        let age = moment.date.timeIntervalSince(last.start)
        let isInFuture = age < -(Limits.clockIsPutRight / .seconds(1))
        guard isInFuture || age >= Limits.betweenDailyScans / .seconds(1) else { return }
        // One engine never starts two in a day, whatever the clock says, and also when the result was not written.
        if let before = scanState.lastDaily,
            moment.elapsed - before < Limits.betweenDailyScans
        {
            return
        }
        scanState.lastDaily = moment.elapsed
        scan()
    }

    /// Takes in each step of a scan. One that ends without its projects was cut off: it leaves the last one.
    private func follow(
        _ steps: AsyncStream<ScanStep>, from start: Date, reading folders: [String]
    ) async {
        for await step in steps {
            guard var progress = scanState.progress else { break }
            switch step {
            case .place(let place, let answer):
                progress.read[place] = PlaceReading(answer, date: time.now.date.wholeSecond)
                progress.reading = progress.order.first { progress.read[$0] == nil }
                scanState.progress = progress
                tell(.scan)
            case .projects(let projects, let unreadable, let elsewhere, let cutOff):
                let scan = DiskScan(
                    start: start, end: time.now.date.wholeSecond, places: progress.read,
                    projects: projects,
                    codeFolders: folders.filter {
                        !unreadable.contains($0) && !elsewhere.contains($0) && !cutOff.contains($0)
                    },
                    unreadableFolders: unreadable, foldersElsewhere: elsewhere,
                    foldersCutOff: cutOff)
                // A folder that was removed while it ran does not come back.
                let now = settings.now.codeFolders ?? []
                finish(scan.without(folders.filter { !now.contains($0) }, keeping: now))
            }
        }
        if scanState.progress != nil {
            scanState.progress = nil
            tell(.scan)
        }
    }

    /// Takes a full scan as the last one. One that cannot be written is shown all the same.
    private func finish(_ scan: DiskScan) {
        scanState.progress = nil
        keep(scan)
    }

    /// Takes it as the last one, also in the record.
    func keep(_ scan: DiskScan) {
        scanState.last = scan
        tryToWrite { try record.keep(scan) }
        tell(.scan)
    }

    private var scanRun: ScanRun {
        ScanRun(scanner: folders, cost: scanCost, clock: scanClock)
    }

    /// Looks for the usual code folders, when the settings do not say which there are: once.
    func lookForCodeFolders() {
        guard settings.now.codeFolders == nil else { return }
        let found = Settings.usualCodeFolders.sorted().map { "\(home)/\($0)" }
            .filter { folders.isFolder($0) }
        tryToWrite { try settings.keepFound(codeFolders: found) }
    }
}
