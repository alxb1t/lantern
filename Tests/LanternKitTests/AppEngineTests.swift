import Foundation
import LanternPretend
import Testing

@testable import LanternKit

/// What an app was given to show and to say.
@MainActor
private final class Screen {
    var icons: [MenuBarIcon] = []
    var words: [String] = []

    func run(_ app: AppEngine) async {
        await app.run(show: { self.icons.append($0) }, say: { self.words.append($0) })
    }
}

@MainActor
@Test func theIconFollowsTheEngine() async throws {
    let trial = try EngineTrial(load: { _ in 12 })
    let screen = Screen()

    // The pretend time comes to its end, and with it the engine.
    trial.time.give(.seconds(600))
    await screen.run(AppEngine { trial.engine })

    // Each time that it changes, and no more often.
    #expect(screen.icons == [MenuBarIcon(), MenuBarIcon(look: .overloaded)])
    #expect(screen.words == [])
}

@MainActor
@Test func aRowThatCannotBeWrittenIsSaid() async throws {
    let trial = try EngineTrial(processes: { manyNames(at: $0) }, mostPages: 20)
    let screen = Screen()

    trial.time.give(.seconds(3_600))
    await screen.run(AppEngine { trial.engine })

    #expect(screen.words.first?.hasPrefix("A row could not be written: ") == true)
    #expect(screen.icons.last?.look == .calm)
}

@MainActor
@Test func anEngineThatIsRefusedLeavesTheAppWithoutData() async throws {
    let folder = try TemporaryFolder()
    try folder.write(Data("no folder".utf8), to: folder.url.appending(path: "taken"))
    let app = AppEngine {
        try Engine(mac: .pretend(), folder: folder.url.appending(path: "taken"))
    }
    let screen = Screen()

    let run = Task { await screen.run(app) }
    while screen.words.isEmpty { try await Task.sleep(for: .milliseconds(5)) }

    #expect(app.engine == nil)
    #expect(screen.icons == [MenuBarIcon()])
    #expect(screen.words.count == 1)
    #expect(screen.words.first?.hasPrefix("The engine does not run: ") == true)

    // The app goes on all the same: it ends when it is told to, and not before.
    var isOver = false
    let end = Task {
        await run.value
        isOver = true
    }
    try await Task.sleep(for: .milliseconds(100))
    #expect(!isOver)
    run.cancel()
    await end.value
}

/// By the time of this Mac: the engine is told to end in the middle of its wait for the next reading.
@MainActor
@Test func whenTheAppEndsSoDoesTheEngine() async throws {
    let folder = try TemporaryFolder()
    let app = AppEngine { try Engine(mac: .pretend(), folder: folder.url) }
    let screen = Screen()

    let run = Task { await screen.run(app) }
    while screen.icons.last?.look != .calm { try await Task.sleep(for: .milliseconds(5)) }
    run.cancel()
    await run.value

    #expect(screen.words == [])
}
