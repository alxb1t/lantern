import Dispatch
import Foundation
import Synchronization
import Testing

@testable import LanternKit

// What a scan holds of a large tree, and how often it asks the system (plan 12, R3-12).

/// A tree with ten files of two names each.
private func linkedTree() throws -> FolderTree {
    let tree = try FolderTree()
    try tree.makeFolder("warp")
    try tree.makeFolder("weft")
    for number in 0..<10 {
        try tree.write(70_000, bytesTo: "warp/thread\(number)")
        try FileManager.default.linkItem(
            atPath: "\(tree.path)/warp/thread\(number)", toPath: "\(tree.path)/weft/again\(number)")
    }
    return tree
}

@Test(arguments: [(3, 7), (10, 0), (Limits.mostLinkedFiles, 0)])
func theFilesWithSeveralLinksAreKeptUpToABound(bound: Int, countedTwice: Int) throws {
    let tree = try linkedTree()
    let file = try tree.bytesOnDisk(of: "warp/thread0")
    let once = try tree.bytesOnDisk(of: ".", "warp", "weft") + 10 * file
    var tally = FolderTally(mostLinked: bound)

    let end = tally.add(tree.path) { true }

    #expect(end == .done)
    #expect(tally.linkedKept == min(bound, 10))
    // Past the bound a file is counted each time it is seen: too high, and never too low.
    #expect(tally.use(asOf: Date()).bytes == once + countedTwice * file)
}

@Test func theBoundOfTheLinkedFilesIsAQuarterOfAMillion() {
    #expect(Limits.mostLinkedFiles == 250_000)
}

/// A walk of so many entries, each of which costs a millisecond of the processor.
private final class LongWalk: FolderScanner {
    let cost = ScanCost()
    private struct Notes {
        var used = Duration.zero
        var readings = 0
        var entries = 0
        var countedHalfway = Duration.zero
    }
    private let notes = Mutex(Notes())
    /// Where the walk stands still until it is let go, and what says that it is there.
    let halt: Int?
    let arrived = DispatchSemaphore(value: 0)
    let letGo = DispatchSemaphore(value: 0)
    let ended = DispatchSemaphore(value: 0)

    init(halt: Int? = nil) {
        self.halt = halt
    }

    func clock() -> Duration {
        notes.withLock {
            $0.readings += 1
            return $0.used
        }
    }

    var readings: Int { notes.withLock(\.readings) }
    var entries: Int { notes.withLock(\.entries) }
    var countedHalfway: Duration { notes.withLock(\.countedHalfway) }

    func measure(_ path: String, goesOn: () -> Bool) -> FolderAnswer? {
        defer { ended.signal() }
        for entry in 0..<1_000 {
            if entry == halt {
                arrived.signal()
                letGo.wait()
            }
            if entry == 600 {
                let counted = cost.total
                notes.withLock { $0.countedHalfway = counted }
            }
            guard goesOn() else { return nil }
            notes.withLock {
                $0.used += .milliseconds(1)
                $0.entries += 1
            }
        }
        return .notFound
    }

    func projects(in codeFolder: String, goesOn: () -> Bool) -> [DependencyProject]? { [] }

    func isFolder(_ path: String) -> Bool { false }

    var run: ScanRun { ScanRun(scanner: self, cost: cost, clock: { [self] in clock() }) }
}

@Test(.timeLimit(.minutes(1)))
func theClockOfTheProcessorIsReadOnceInSomeHundredEntries() async {
    let walk = LongWalk()

    for await _ in walk.run.steps(places: [(.appCaches, "/warp")], codeFolders: nil) {}

    // At the start, at each 256th question, and at the end.
    #expect(walk.readings <= 6)
    // What was used is counted while the walk goes on, and all of it at its end.
    #expect(walk.countedHalfway >= .milliseconds(500))
    #expect(walk.cost.total == .milliseconds(1_000))
}

@Test(.timeLimit(.minutes(1)))
func aScanThatIsStoppedStopsBeforeTheNextEntry() async {
    let walk = LongWalk(halt: 10)
    let steps = walk.run.steps(places: [(.appCaches, "/warp")], codeFolders: nil)
    let listening = Task { for await _ in steps {} }
    await withCheckedContinuation { there in
        Thread.detachNewThread {
            walk.arrived.wait()
            there.resume()
        }
    }

    listening.cancel()
    await listening.value
    walk.letGo.signal()
    await withCheckedContinuation { over in
        Thread.detachNewThread {
            walk.ended.wait()
            over.resume()
        }
    }

    #expect(walk.entries == 10)
}
