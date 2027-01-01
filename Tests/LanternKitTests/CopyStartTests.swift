import Darwin
import Foundation
import Testing

@testable import LanternKit

// One copy of the app runs at a time (plan 11, D7). The lock is real, on a file in a folder of the test; the port is
// the test's own. `OneCopyTests` does the same with the port of the app.

/// A port as one that holds its name sees it.
@MainActor
private final class PretendPort: CopyPort {
    /// Somebody else has the name, and it is not to be had.
    var isHeld = false
    /// What the holder of the name says, by how often it has been asked. Nothing: it says nothing, or nobody is there.
    var says: (Int) -> CopyAnswer? = { _ in nil }
    private(set) var asked = 0
    private(set) var isTaken = false
    /// Who has the name takes all the time that it is given before it says nothing.
    var takesAllItsTime = false
    private(set) var longest = Duration.zero
    /// So often the port is not to be had yet: the copy that had it is still going.
    var refusals = 0

    func ask(for time: Duration) -> CopyAnswer? {
        asked += 1
        longest = max(longest, time)
        let answer = says(asked)
        if takesAllItsTime { Thread.sleep(forTimeInterval: time / .seconds(1)) }
        return answer
    }

    func take() -> String? {
        guard !isHeld else { return nil }
        guard refusals == 0 else {
            refusals -= 1
            return nil
        }
        isTaken = true
        return "the port"
    }
}

/// How a start ends, and the port that it got.
private enum Ends: Equatable {
    case first(port: String?)
    case second, noAnswer
}

@MainActor
private func start(
    _ lock: CopyLock?, _ port: PretendPort, patience: Duration = .seconds(10)
) -> Ends {
    let start = CopyStart.of(lock: lock, port: port, patience: patience) {
        Issue.record("The lock failed: \($0)")
    }
    return switch start {
    case .first(let held): .first(port: held)
    case .second: .second
    case .noAnswer: .noAnswer
    }
}

/// A lock that a running copy holds.
private func held(in folder: TemporaryFolder) throws -> CopyLock {
    let lock = try CopyLock(in: folder.url)
    try #require(try lock.take())
    return lock
}

@MainActor
@Test func withTheLockFreeAndNobodyOnThePortTheStartIsTheFirst() throws {
    let folder = try TemporaryFolder()

    #expect(try start(CopyLock(in: folder.url), PretendPort()) == .first(port: "the port"))
}

/// Whoever holds a name in the session does not decide whether Lantern starts.
@MainActor
@Test func withTheLockFreeWhoeverAnswersOnThePortIsNotHeard() throws {
    let folder = try TemporaryFolder()
    let port = PretendPort()
    port.isHeld = true
    port.says = { _ in .opens }

    #expect(try start(CopyLock(in: folder.url), port) == .first(port: nil))
    #expect(port.asked == 0)
}

@MainActor
@Test func withTheLockHeldTheStartIsTheSecondAndTheHolderIsAsked() throws {
    let folder = try TemporaryFolder()
    let holder = try held(in: folder)
    let port = PretendPort()
    port.says = { _ in .opens }

    #expect(try start(CopyLock(in: folder.url), port) == .second)
    #expect(port.asked == 1)
    #expect(!port.isTaken)
    withExtendedLifetime(holder) {}
}

/// It has its lock and not yet its port.
@MainActor
@Test func oneThatIsJustStartingIsWaitedFor() throws {
    let folder = try TemporaryFolder()
    let holder = try held(in: folder)
    let port = PretendPort()
    port.says = { $0 < 3 ? nil : .opens }

    #expect(try start(CopyLock(in: folder.url), port) == .second)
    #expect(port.asked == 3)
    withExtendedLifetime(holder) {}
}

/// One that ends says so; one that dies says nothing. The start takes over from either.
@MainActor
@Test(arguments: [CopyAnswer.ends, nil])
func aStartWaitsForTheLockOfOneThatGoes(said: CopyAnswer?) throws {
    let folder = try TemporaryFolder()
    var holder: CopyLock? = try held(in: folder)
    let port = PretendPort()
    port.says = {
        if $0 == 3 { holder = nil }
        return said
    }

    #expect(try start(CopyLock(in: folder.url), port) == .first(port: "the port"))
    #expect(holder == nil)
}

@MainActor
@Test func aHolderThatDoesNotAnswerIsNotWaitedForWithoutEnd() throws {
    let folder = try TemporaryFolder()
    let holder = try held(in: folder)
    let port = PretendPort()

    let ends = try start(CopyLock(in: folder.url), port, patience: .milliseconds(300))

    #expect(ends == .noAnswer)
    #expect(!port.isTaken)
    withExtendedLifetime(holder) {}
}

/// A copy is ended and started again at once: the old one goes while the new one waits for a port that says nothing.
/// The lock is tried again all the while, and once more when the patience is over.
@MainActor
@Test(arguments: [Duration.seconds(10), .milliseconds(300)])
func aLockThatIsFreedWhileThePortSaysNothingIsTaken(patience: Duration) throws {
    let folder = try TemporaryFolder()
    var holder: CopyLock? = try held(in: folder)
    let port = PretendPort()
    port.takesAllItsTime = true
    port.says = { _ in
        holder = nil
        return nil
    }

    let ends = try start(CopyLock(in: folder.url), port, patience: patience)

    #expect(ends == .first(port: "the port"))
    #expect(holder == nil)
    // No question takes all the patience: between two the lock is tried.
    #expect(port.longest <= .seconds(1))
}

/// The copy that goes frees its lock before its port. With the lock taken at the last try, the port still has its time.
@MainActor
@Test func aLockTakenAtTheLastTryStillWaitsForThePort() throws {
    let folder = try TemporaryFolder()
    var holder: CopyLock? = try held(in: folder)
    let port = PretendPort()
    port.takesAllItsTime = true
    port.refusals = 1
    port.says = { _ in
        holder = nil
        return nil
    }

    let ends = try start(CopyLock(in: folder.url), port, patience: .milliseconds(300))

    #expect(ends == .first(port: "the port"))
    #expect(holder == nil)
}

/// Where no lock can be had, the port alone says whether a copy runs.
@MainActor
@Test func withoutALockThePortDecides() {
    let free = PretendPort()
    #expect(start(nil, free) == .first(port: "the port"))

    let answered = PretendPort()
    answered.isHeld = true
    answered.says = { _ in .opens }
    #expect(start(nil, answered) == .second)

    let silent = PretendPort()
    silent.isHeld = true
    #expect(start(nil, silent, patience: .milliseconds(300)) == .noAnswer)
}

/// Of two that start at the same moment, one has it. Each time in a folder of its own: a program that a test beside this
/// one is just starting may still have the file of the time before, and then neither would have it.
@Test func theLockHasOneHolder() async throws {
    for _ in 0..<20 {
        let folder = try TemporaryFolder()
        let locks = [try CopyLock(in: folder.url), try CopyLock(in: folder.url)]
        let took = try await withThrowingTaskGroup(of: Bool.self) { group in
            for lock in locks {
                nonisolated(unsafe) let lock = lock
                group.addTask { try lock.take() }
            }
            return try await group.reduce(into: 0) { $0 += $1 ? 1 : 0 }
        }
        #expect(took == 1)
    }
}

/// A test beside this one may just be starting a program, which has the file for that moment.
private func isFree(_ folder: TemporaryFolder) throws -> Bool {
    let lock = try CopyLock(in: folder.url)
    let end = ContinuousClock.now + .seconds(10)
    while try !lock.take() {
        guard ContinuousClock.now < end else { return false }
        Thread.sleep(forTimeInterval: 0.01)
    }
    return true
}

@Test func aCopyThatEndsFreesTheLockWithoutDoingAnythingForIt() throws {
    let folder = try TemporaryFolder()
    do {
        let holder = try held(in: folder)
        #expect(try !CopyLock(in: folder.url).take())
        withExtendedLifetime(holder) {}
    }

    #expect(try isFree(folder))
}

/// A tool that outlives the app would hold the lock, and Lantern would not start until that one had ended.
@Test func aProgramThatTheAppStartsDoesNotHaveTheLock() throws {
    let folder = try TemporaryFolder()
    var program: pid_t = 0
    do {
        let holder = try held(in: folder)
        let arguments = [strdup("/bin/sleep"), strdup("60"), nil]
        defer { for text in arguments { free(text) } }
        try #require(posix_spawn(&program, "/bin/sleep", nil, nil, arguments, [nil]) == 0)
        withExtendedLifetime(holder) {}
    }
    defer {
        kill(program, SIGKILL)
        waitpid(program, nil, 0)
    }

    #expect(try isFree(folder))
}

private func rights(_ url: URL) throws -> Int? {
    try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int
}

@Test func theLockIsAFileInTheDataFolderForTheUserAlone() throws {
    let home = try TemporaryFolder()
    let folder = home.url.appending(path: "Lantern")

    _ = try CopyLock(in: folder)

    #expect(try rights(folder) == 0o700)
    #expect(try rights(folder.appending(path: "lock")) == 0o600)
    #expect(try DataFolder.url(environment: ["LANTERN_FOLDER": folder.path]).path == folder.path)
}

/// A link in its place leads nowhere that the app is to write; a pipe would never answer an open.
@Test(arguments: ["a link to a file", "a link to nothing", "a pipe", "a folder"])
func somethingElseInThePlaceOfTheLockIsNotOpened(what: String) throws {
    let folder = try TemporaryFolder()
    let lock = folder.url.appending(path: "lock")
    let elsewhere = folder.url.appending(path: "elsewhere")
    switch what {
    case "a pipe": try #require(mkfifo(lock.path, 0o600) == 0)
    case "a folder":
        try FileManager.default.createDirectory(at: lock, withIntermediateDirectories: false)
    default:
        if what == "a link to a file" { try folder.write(Data(), to: elsewhere) }
        try FileManager.default.createSymbolicLink(at: lock, withDestinationURL: elsewhere)
    }

    #expect(throws: (any Error).self) { try CopyLock(in: folder.url) }

    #expect(
        FileManager.default.fileExists(atPath: elsewhere.path) == (what == "a link to a file"))
}
