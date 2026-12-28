import Foundation
import Synchronization

/// What a thread of a scan has read, one after the other. Of a scan of the code folders the projects come last, so they
/// say that it is done.
enum ScanStep: Sendable {
    case place(KnownPlace, FolderAnswer)
    case projects([DependencyProject])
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
            // Also says what it used since the last question: a long reading is counted while it goes on.
            func goesOn() -> Bool {
                let used = clock()
                cost.add(used - noted)
                noted = used
                return !cut.value
            }
            defer { giver.finish() }
            for (place, path) in places {
                guard goesOn() else { return }
                let answer = scanner.measure(path, goesOn: goesOn)
                guard goesOn() else { return }
                // Nothing although nobody said to stop: an error cut the walk off. Such a place is one that could not be
                // read: its row says so, and the scan goes on to its end.
                giver.yield(.place(place, answer ?? .notAllowed))
            }
            guard let codeFolders else { return }
            var projects: [DependencyProject] = []
            for folder in codeFolders {
                // Nothing when the search was cut off, also by an error: the scan then ends without a result, and the last
                // one stays. A place has a row to say that it was not read, but projects would be gone from their list
                // without a word. Only short memory makes `fts` give up here, and that passes: the walk opens each
                // folder by its full path, so one that is too long is refused and noted long before the 65 535 bytes at
                // which `fts` itself stops.
                guard let found = scanner.projects(in: folder, goesOn: goesOn), goesOn() else {
                    return
                }
                projects += found
            }
            giver.yield(.projects(projects))
        }
        thread.name = "lantern.scan"
        thread.start()
        return steps
    }
}
