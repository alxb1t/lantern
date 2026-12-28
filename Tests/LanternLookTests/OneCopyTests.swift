import Foundation
import Testing

@testable import LanternLook

// `make trial` proves the same with two processes.

/// A name that no other run of the tests has.
private func name() -> String { "com.acme.loom.\(UUID().uuidString)" }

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
    let name = name()
    var opened = 0
    let first = try #require(OneCopy.start(as: name).first)
    first.listen {
        opened += 1
        return .opens
    }

    #expect(OneCopy.start(as: name).isSecond)
    #expect(OneCopy.start(as: name).isSecond)
    #expect(opened == 2)
}

/// A trial has a name of its own.
@MainActor
@Test func copiesOfTwoNamesDoNotMeet() throws {
    let name = name()
    let app = try #require(OneCopy.start(as: name).first)
    app.listen {
        Issue.record("The trial has met the app")
        return .opens
    }
    #expect(OneCopy.start(as: name + ".trial").first != nil)
}

@MainActor
private final class Ending {
    var copy: OneCopy?
    init(copy: OneCopy?) { self.copy = copy }
}

/// One that ends opens nothing any more: the second waits until it has gone, and is the first then.
@MainActor
@Test func aSecondStartTakesOverFromOneThatEnds() throws {
    let name = name()
    let ending = Ending(copy: OneCopy.start(as: name).first)
    var asked = 0
    try #require(ending.copy).listen {
        asked += 1
        if asked == 3 {
            RunLoop.main.perform { MainActor.assumeIsolated { ending.copy = nil } }
        }
        return .ends
    }

    #expect(OneCopy.start(as: name).first != nil)
    #expect(asked >= 3)
}

@MainActor
@Test func oneThatDoesNotAnswerIsNotWaitedForWithoutEnd() throws {
    let name = name()
    let first = try #require(OneCopy.start(as: name).first)

    guard case .noAnswer = OneCopy.start(as: name, patience: .milliseconds(300)) else {
        Issue.record("It had an answer")
        return
    }
    withExtendedLifetime(first) {}
}
