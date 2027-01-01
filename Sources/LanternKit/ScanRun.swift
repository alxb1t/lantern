import Foundation
import Synchronization

/// What a thread of a scan has read, one after the other. Of a scan of the code folders the projects come last, so they
/// say that it is done.
enum ScanStep: Sendable {
    case place(KnownPlace, FolderAnswer)
    case projects(
        [DependencyProject], unreadable: [String], elsewhere: [String], cutOff: [String])
}

/// The CPU time that the threads of the scans used, as they say it while they run.
final class ScanCost: Sendable {
    private let used = Mutex(Duration.zero)

    var total: Duration { used.withLock(\.self) }

    func add(_ time: Duration) { used.withLock { $0 += time } }
}

/// Says to a thread that nobody waits for it any more.
private final class Cut: Sendable {
    private let isCut = Mutex(false)

    var value: Bool { isCut.withLock(\.self) }

    func set() { isCut.withLock { $0 = true } }
}

/// Reads folders on a thread of its own, away from the threads that Swift shares out: a reading blocks for long, and
/// for good while macOS asks the user about a folder.
struct ScanRun: Sendable {
    let scanner: any FolderScanner
    let cost: ScanCost
    /// The CPU time of the thread that asks.
    let clock: @Sendable () -> Duration

    /// Measures these places, and then looks for the projects of the code folders, when there are any to look at. It
    /// gives each as it is read. Who stops listening, also by being cancelled, has it end at its next question; a thread
    /// that does not ask is left to itself.
    func steps(places: [(KnownPlace, String)], codeFolders: [String]?) -> AsyncStream<ScanStep> {
        let (steps, giver) = AsyncStream.makeStream(of: ScanStep.self)
        let cut = Cut()
        giver.onTermination = { _ in cut.set() }
        let thread = Thread { [self] in
            ScanThread.lowerPriority()
            var noted = clock()
            var questions = 0
            // Says what it used since it was last counted.
            func count() {
                let used = clock()
                cost.add(used - noted)
                noted = used
            }
            // A walk asks before each entry. The clock is read for only some of them, and a long reading is counted while
            // it goes on all the same.
            func goesOn() -> Bool {
                questions += 1
                if questions.isMultiple(of: Limits.entriesToAClockReading) { count() }
                return !cut.value
            }
            // The last of it is counted before the stream ends, however it ends.
            defer {
                count()
                giver.finish()
            }
            for (place, path) in places {
                guard goesOn() else { return }
                let answer = scanner.measure(path, goesOn: goesOn)
                guard goesOn() else { return }
                count()
                // Nothing although nobody said to stop: an error cut the walk off. Its row says so, and the scan goes on to
                // its end.
                giver.yield(.place(place, answer ?? .notRead))
            }
            guard let codeFolders else { return }
            var projects: [DependencyProject] = []
            var read: [String] = []
            var unreadable: [String] = []
            var elsewhere: [String] = []
            var cutOff: [String] = []
            // Those around before those inside them, and else in the order of the list.
            func around(_ folder: String) -> Int {
                codeFolders.count { $0 != folder && CodeFolder.isReached(folder, from: $0) }
            }
            for folder in codeFolders.sorted(by: { around($0) < around($1) }) {
                // Before anything else: it is not opened, and the walk of one around it has not been into it either.
                if scanner.isElsewhere(folder) {
                    elsewhere.append(folder)
                    continue
                }
                // What a walk before has been through is not read again. One inside a folder that could not be opened
                // is read by itself.
                if read.contains(where: { CodeFolder.isReached(folder, from: $0) }) { continue }
                guard scanner.opens(folder) else {
                    unreadable.append(folder)
                    continue
                }
                let found = scanner.projects(in: folder, goesOn: goesOn)
                // A scan that was told to stop ends without a result, and the last one stays.
                guard goesOn() else { return }
                // Nothing although nobody said to stop: an error cut the search off. The projects that it found are not
                // all of them, so the folder has a row that says so, in their place. Only short memory makes `fts` give
                // up here: the walk opens each folder by its full path, so one that is too long is refused and noted
                // long before the 65 535 bytes at which `fts` itself stops.
                guard let found else {
                    cutOff.append(folder)
                    continue
                }
                read.append(folder)
                projects += found
            }
            count()
            let all = Self.once(projects)
            giver.yield(
                .projects(all, unreadable: unreadable, elsewhere: elsewhere, cutOff: cutOff))
        }
        thread.name = "lantern.scan"
        thread.start()
        return steps
    }

    /// Each project once, by its path: the walk from the root of the disk finds those of the other folders too. The
    /// larger one stays, for the walk from further up may not get to the bottom of it.
    private static func once(_ projects: [DependencyProject]) -> [DependencyProject] {
        var all: [DependencyProject] = []
        var places: [String: Int] = [:]
        for project in projects {
            if let place = places[project.path] {
                if project.bytes > all[place].bytes { all[place] = project }
            } else {
                places[project.path] = all.count
                all.append(project)
            }
        }
        return all
    }
}
