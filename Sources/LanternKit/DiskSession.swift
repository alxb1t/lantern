import Foundation

/// The Disk view for as long as the app lives: what it was told of the engine, the sort, and what is done there. It says
/// what the view shows each time that this is new.
///
/// The scan is the engine's: it goes on when the view is left.
@MainActor
public final class DiskSession {
    private let engine: Engine?
    private let home: String
    private let actions: (any FileActions)?
    private let clock: @MainActor () -> ClockStyle
    private let date: @MainActor () -> Date
    private let pause: @Sendable (Duration) async -> Void
    private let announce: @MainActor (String) -> Void
    private let show: @MainActor (DiskContent) -> Void

    /// Stays until the app ends.
    private var sort = DiskSort.size
    private var isLong = false
    private var copied: String?
    /// How often a path was copied, so that the end of one pause does not take the mark of a later one.
    private var copies = 0
    /// What the engine said last of the disk.
    private var state: DiskState
    private var shown: DiskContent?
    /// When the content was built last: its words of days are those of that day.
    private var built: Date?
    /// `Open System Settings` was pressed, and a place may still be refused.
    private var isAwaitingAllowance = false
    /// A return waits for the end of a scan.
    private var isAwaitingScan = false
    /// What is asked of the engine, and the pauses of `Copied`, until each is over.
    private var errands: [Int: Task<Void, Never>] = [:]
    private var number = 0

    public init(
        _ app: AppEngine, actions: (any FileActions)? = nil,
        clock: @escaping @MainActor () -> ClockStyle = { .system },
        date: @escaping @MainActor () -> Date = { Date() },
        pause: @escaping @Sendable (Duration) async -> Void = { try? await Task.sleep(for: $0) },
        announce: @escaping @MainActor (String) -> Void = { _ in },
        show: @escaping @MainActor (DiskContent) -> Void
    ) {
        let engine = app.engine
        self.engine = engine
        // Without an engine the places are still those of this user's home folder.
        home = engine?.home ?? NSHomeDirectory()
        self.actions = actions
        self.clock = clock
        self.date = date
        self.pause = pause
        self.announce = announce
        self.show = show
        state = DiskState()
    }

    /// Lasts for as long as the Disk view is seen, until its task is cancelled. The words of days and ages turn over with
    /// whatever comes after midnight.
    public func follow() async {
        guard let engine else {
            if !Task.isCancelled { tell() }
            return
        }
        let changes = await engine.changes()
        await read(engine)
        for await change in changes {
            switch change {
            case .disk, .scan: await read(engine)
            case .minute, .asleep, .load, .noData: turnOver()
            case .processes, .power, .services, .health, .notRecorded, .givesWay: continue
            }
        }
    }

    public func take(_ step: DiskStep) {
        switch step {
        case .rescan:
            guard let engine else { return }
            run { [announce] in
                if await engine.scanToItsEnd() { announce(Announcement.scanFinished) }
            }
        case .sort(let sort):
            self.sort = sort
            tell()
        case .showMore:
            isLong = true
            tell()
        case .showInFinder(let path):
            actions?.showInFinder(path)
        case .copyPath(let path):
            copy(path)
        case .openSystemSettings:
            actions?.openSystemSettings()
            isAwaitingAllowance = true
        }
    }

    /// The app is the active one again. After `Open System Settings` the user may have allowed a folder there, so the
    /// refused places are read once more (plan 05, D14), whether the view is seen or not. A return may come before the
    /// folder is allowed, so this is done at each one for as long as a place is refused. A scan that runs has its end
    /// first.
    public func appBecameActive() {
        guard isAwaitingAllowance, !isAwaitingScan, let engine else { return }
        isAwaitingScan = true
        run { [weak self] in
            await engine.scanEnded()
            self?.isAwaitingScan = false
            await engine.readRefusedAgain()
            if await !engine.hasRefusedPlaces { self?.isAwaitingAllowance = false }
        }
    }

    /// The view is left, or the window closes: the long list and what was copied are dropped, and so is what was read,
    /// so that no old number is seen again.
    public func leave() {
        state = DiskState()
        shown = nil
        built = nil
        isLong = false
        copied = nil
        copies += 1
    }

    /// Waits until all that was asked is answered, and every pause is over.
    func settled() async {
        while let task = errands.values.first { await task.value }
    }

    private func read(_ engine: Engine) async {
        let new = await engine.diskState
        guard !Task.isCancelled else { return }
        state = new
        tell()
    }

    /// Says it anew when the day is another than the one it was said on.
    private func turnOver() {
        guard !Task.isCancelled, let built, !clock().isSameDay(built, date()) else { return }
        tell()
    }

    /// The symbol is a checkmark for 2 seconds.
    private func copy(_ path: String) {
        actions?.copyPath(path)
        copied = path
        copies += 1
        tell()
        if actions != nil { announce(Announcement.pathCopied) }
        let number = copies
        run { [weak self, pause] in
            await pause(.seconds(2))
            guard let self, number == copies else { return }
            copied = nil
            tell()
        }
    }

    private func run(_ work: @escaping @MainActor () async -> Void) {
        number += 1
        let number = number
        errands[number] = Task { [weak self] in
            await work()
            self?.errands[number] = nil
        }
    }

    private func tell() {
        let now = date()
        built = now
        let content = DiskContent(
            state, now: now, home: home, sort: sort, isLong: isLong, copied: copied, clock: clock())
        guard content != shown else { return }
        shown = content
        show(content)
    }
}
