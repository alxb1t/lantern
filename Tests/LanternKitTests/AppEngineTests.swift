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
    let trial = try await EngineTrial(load: { _ in 140 })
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
    let trial = try await EngineTrial(processes: { manyNames(at: $0) }, mostPages: 20)
    let screen = Screen()

    trial.time.give(.seconds(3_600))
    await screen.run(AppEngine { trial.engine })

    #expect(screen.words.first?.hasPrefix("A row could not be written: ") == true)
    #expect(screen.icons.last?.look == .calm)
}

/// An engine that costs 5% of one core for its first ten minutes, and nothing after them.
private func dearAtFirst(_ time: PretendTime) async throws -> EngineTrial {
    try await EngineTrial(
        time: time,
        changing: { mac in
            mac.cost = PretendReader {
                Cost(
                    own: min(time.now.elapsed, .seconds(600)) * 0.05, tools: .zero, memoryBytes: 0,
                    mostMemoryBytes: 0)
            }
        })
}

/// So a run on the Mac can be read (plan 12, row 7).
@MainActor
@Test func thatTheScheduleGivesWayAndComesBackIsSaid() async throws {
    let time = PretendTime()
    let trial = try await dearAtFirst(time)
    let screen = Screen()
    let app = AppEngine { trial.engine }

    // Ten minutes at a time: the changes of hours would not all wait for who says them.
    for _ in 0..<24 {
        time.give(.seconds(600))
        await screen.run(app)
    }

    #expect(screen.words.count == 2)
    #expect(screen.words.first?.contains("The engine costs") == true)
    #expect(screen.words.first?.hasSuffix("the services are read each 2 min") == true)
    #expect(screen.words.last?.hasSuffix("nothing gives way any more") == true)
}

@MainActor
@Test(.timeLimit(.minutes(1))) func anEngineThatIsRefusedLeavesTheAppWithoutData() async throws {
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
@Test(.timeLimit(.minutes(1))) func whenTheAppEndsSoDoesTheEngine() async throws {
    let folder = try TemporaryFolder()
    let app = AppEngine { try Engine(mac: .pretend(), folder: folder.url) }
    let screen = Screen()

    let run = Task { await screen.run(app) }
    while screen.icons.last?.look != .calm { try await Task.sleep(for: .milliseconds(5)) }
    run.cancel()
    await run.value

    #expect(screen.words == [])
}

/// A screen that is open, and all that it was given to show.
@MainActor
private final class OpenScreen<Content: Sendable> {
    typealias Show = @MainActor (Content) -> Void
    private(set) var shown: [Content] = []
    private var following: Task<Void, Never>?

    init(_ follow: @escaping @MainActor (@escaping Show) async -> Void) async throws {
        following = Task { await follow { self.shown.append($0) } }
        try await wait { !$0.isEmpty }
    }

    func wait(until isDone: ([Content]) -> Bool) async throws {
        while !isDone(shown) { try await Task.sleep(for: .milliseconds(5)) }
    }

    func close() async {
        following?.cancel()
        await following?.value
    }
}

@MainActor
private func openPopover(_ app: AppEngine) async throws -> OpenScreen<PopoverContent> {
    try await OpenScreen { await app.followPopover(clock: { PopoverScene.clock }, show: $0) }
}

@MainActor
private func openWindow(_ app: AppEngine) async throws -> OpenScreen<WindowContent> {
    try await OpenScreen { await app.followWindow(clock: { PopoverScene.clock }, show: $0) }
}

/// The window shows nothing of the last hour, and of what is read each few seconds only what the engine holds itself
/// (plan 12, row 10).
@MainActor
@Test(.timeLimit(.minutes(2)))
func theOpenWindowAsksTheRecordForNothingAtAReading() async throws {
    let trial = try await EngineTrial()
    await trial.run(for: .seconds(900))
    let window = try await openWindow(AppEngine { trial.engine })
    let before = await trial.engine.statementsRun

    await trial.engine.tell(.load)
    await trial.engine.tell(.disk)
    // Something that the window shows, so that it is known that those before it were taken.
    trial.time.pass(.seconds(600))
    await trial.engine.tell(.noData)
    try await window.wait { $0.last?.readTime == "No reading yet" }

    #expect(await trial.engine.statementsRun == before)
    await window.close()
}

/// With a record that is refused nothing is read, but the user looks at the screen all the same.
@MainActor
@Test(.timeLimit(.minutes(2)))
func withoutAnEngineAnOpenScreenAsksForTheUsersActivityToo() async throws {
    let folder = try TemporaryFolder()
    try folder.write(Data("no folder".utf8), to: folder.url.appending(path: "taken"))
    let app = AppEngine {
        try Engine(mac: .pretend(), folder: folder.url.appending(path: "taken"))
    }
    let mac = PretendActivities()
    let run = Task { await app.run(show: { _ in }, say: { _ in }, activities: mac) }
    while mac.going.isEmpty { try await Task.sleep(for: .milliseconds(5)) }

    let popover = try await openPopover(app)
    #expect(mac.going == [.user])
    await popover.close()
    #expect(mac.going == [.background])

    let window = try await openWindow(app)
    #expect(mac.going == [.user])
    await window.close()
    #expect(mac.going == [.background])

    run.cancel()
    await run.value
}

/// With no screen open the app asks macOS for the least that keeps its readings on time (plan 12, D10).
@MainActor
@Test(.timeLimit(.minutes(2)))
func theAppAsksForTheUsersActivityOnlyWhileAScreenIsOpen() async throws {
    let trial = try await EngineTrial()
    let app = AppEngine { trial.engine }
    let mac = PretendActivities()
    trial.time.give(.seconds(1))
    await app.run(show: { _ in }, say: { _ in }, activities: mac)
    #expect(mac.going == [.background])

    let popover = try await openPopover(app)
    #expect(mac.going == [.user])
    let window = try await openWindow(app)
    await popover.close()
    #expect(mac.going == [.user])
    await window.close()
    #expect(mac.going == [.background])

    // The next one is begun before the last is ended, and no more often than it changes.
    #expect(
        mac.asked == [
            "begin background", "begin user", "end background", "begin background", "end user",
        ])
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func anOpenPopoverFollowsTheEngine() async throws {
    let times = Times()
    let trial = try await EngineTrial(load: { time in
        times.add(time)
        return time < .seconds(20) ? 2 : 140
    })
    let popover = try await openPopover(AppEngine { trial.engine })

    await trial.run(for: .seconds(30))
    try await popover.wait { $0.last?.line == "Overloaded since 11:00." }
    await popover.close()

    #expect(popover.shown.first?.line == "No reading yet.")
    // Each is something new.
    #expect(!zip(popover.shown, popover.shown.dropFirst()).contains { $0 == $1 })
    #expect(times.take() == [0, 5, 10, 15, 20, 25, 30])

    // Closed, it costs nothing: the load is read again as without a screen, in a busy time each ten seconds.
    await trial.run(for: .seconds(30))
    #expect(times.take() == [40, 50, 60])
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func aPopoverThatOpensLateSaysAtOnceWhatWasReadLast() async throws {
    let trial = try await EngineTrial(load: { _ in 70 })
    await trial.run(for: .seconds(660))

    let popover = try await openPopover(AppEngine { trial.engine })
    await popover.close()

    #expect(popover.shown.map(\.line) == ["Busy since 11:00."])
    #expect(popover.shown.first?.readTime == "Read 11:11:00")
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func withoutAnEngineThePopoverHasNoData() async throws {
    struct Refused: Error {}
    let popover = try await openPopover(AppEngine { throw Refused() })
    await popover.close()

    // With the words that say why (plan 12, D14).
    #expect(popover.shown.map(\.line) == ["Lantern cannot open its record."])
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func thePopoverAndTheWindowTogetherAreScreensUntilBothAreClosed() async throws {
    let times = Times()
    let trial = try await EngineTrial(load: { time in
        times.add(time)
        return 2
    })
    let app = AppEngine { trial.engine }
    let popover = try await openPopover(app)
    let window = try await openWindow(app)

    await trial.run(for: .seconds(10))
    try await window.wait { $0.last?.readTime == "Read 11:00:10" }
    #expect(window.shown.first?.readTime == "No reading yet")
    #expect(times.take() == [0, 5, 10])

    await popover.close()
    await trial.run(for: .seconds(10))
    try await window.wait { $0.last?.readTime == "Read 11:00:20" }
    #expect(times.take() == [15, 20])

    await window.close()
    await trial.run(for: .seconds(60))
    #expect(times.take() == [60])
}
