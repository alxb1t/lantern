import Foundation
import LanternKit
import Testing

@testable import LanternLook
@testable import LanternOutside

// `make trial` proves the same with two processes. `CopyStartTests` has the steps of a start, with a port of its own.

/// A name and a data folder that no other run of the tests has. The folder is gone when the test lets go of this.
private final class Loom {
    let name = "com.acme.loom.\(UUID().uuidString)"
    let folder = FileManager.default.temporaryDirectory
        .appending(path: "lantern-test-\(UUID().uuidString)")

    deinit { try? FileManager.default.removeItem(at: folder) }

    @MainActor
    func start(patience: Duration = .seconds(10)) -> OneCopy.Start {
        OneCopy.start(as: name, in: folder, patience: patience) { Issue.record("\($0)") }
    }
}

extension OneCopy.Start {
    fileprivate var first: OneCopy? {
        if case .first(let first) = self { first } else { nil }
    }
    fileprivate var isSecond: Bool {
        if case .second = self { true } else { false }
    }
}

@MainActor
@Test func aSecondStartHasTheFirstOpenItsWindow() throws {
    let loom = Loom()
    var opened = 0
    let first = try #require(loom.start().first)
    first.listen {
        opened += 1
        return .opens
    }

    #expect(loom.start().isSecond)
    #expect(loom.start().isSecond)
    #expect(opened == 2)
}

/// A trial has a name and a folder of its own.
@MainActor
@Test func copiesOfTwoNamesDoNotMeet() throws {
    let loom = Loom()
    let trial = Loom()
    let app = try #require(loom.start().first)
    app.listen {
        Issue.record("The trial has met the app")
        return .opens
    }

    let other = try #require(trial.start().first)

    #expect(other.canBeAsked)
    withExtendedLifetime(app) {}
}

/// Whoever holds the name does not decide whether Lantern starts: with its lock free it does, whatever the holder of
/// the name would answer.
@MainActor
@Test func aNameThatAnotherHasDoesNotKeepTheAppFromStarting() throws {
    let held = Loom()
    let holder = try #require(held.start().first)
    var asked = 0
    holder.listen {
        asked += 1
        return .opens
    }
    let folder = Loom()

    do {
        let start = OneCopy.start(as: held.name, in: folder.folder) { Issue.record("\($0)") }
        let app = try #require(start.first)
        #expect(!app.canBeAsked)
        // It listens to nothing, and that is no fault.
        app.listen { .opens }
    }

    #expect(asked == 0)
    // The holder has its port still.
    #expect(held.start().isSecond)
    #expect(asked == 1)
}

@MainActor
private final class Ending {
    var copy: OneCopy?
    init(copy: OneCopy?) { self.copy = copy }
}

/// One that ends opens nothing any more: the second waits until it has gone, and is the first then.
@MainActor
@Test func aSecondStartTakesOverFromOneThatEnds() throws {
    let loom = Loom()
    let ending = Ending(copy: loom.start().first)
    var asked = 0
    try #require(ending.copy).listen {
        asked += 1
        if asked == 3 {
            RunLoop.main.perform { MainActor.assumeIsolated { ending.copy = nil } }
        }
        return .ends
    }

    let next = try #require(loom.start().first)

    #expect(next.canBeAsked)
    #expect(asked >= 3)
}

@MainActor
@Test func oneThatDoesNotAnswerIsNotWaitedForWithoutEnd() throws {
    let loom = Loom()
    let first = try #require(loom.start().first)

    guard case .noAnswer = loom.start(patience: .milliseconds(300)) else {
        Issue.record("It had an answer")
        return
    }
    withExtendedLifetime(first) {}
}

/// Where the folder gives no lock, the port says whether a copy runs, as it did before there was one.
@MainActor
@Test func withoutAFolderThePortDecides() throws {
    let loom = Loom()
    let start = { OneCopy.start(as: loom.name, in: nil) { Issue.record("\($0)") } }
    let first = try #require(start().first)
    first.listen { .opens }

    #expect(start().isSecond)
}
