import Foundation
import LanternPretend
import Synchronization
import Testing

@testable import LanternKit

private let clock = ClockStyle(has24Hours: true, timeZone: .gmt)
private let home = Mac.pretendHome
private let loomFile = "\(home)/Library/LaunchAgents/com.acme.loom.plist"
private let loom = ServiceID(label: "com.acme.loom", domain: .user(Mac.pretendUser))

/// What the view was told last.
@MainActor
private final class Shown {
    var all: [HogsContent] = []
    var list: HogsContent.Services? { all.last?.services }
}

/// The questions for the runs of Apple's, in their order.
private final class Asked: Sendable {
    private let labels = Mutex<[String]>([])
    var all: [String] { labels.withLock(\.self) }
    func add(_ label: String) { labels.withLock { $0.append(label) } }
    var ofApples: [String] { all.filter { $0.hasPrefix("com.apple.") } }
}

/// The pauses that the view asked for, each of which lasts until the test ends it.
private final class Pauses: Sendable {
    private let gates = Mutex<[(Duration, AsyncStream<Void>.Continuation)]>([])
    var durations: [Duration] { gates.withLock { $0.map(\.0) } }

    func wait(_ duration: Duration) async {
        let (ends, end) = AsyncStream<Void>.makeStream()
        gates.withLock { $0.append((duration, end)) }
        for await _ in ends {}
    }

    func end(_ place: Int) {
        gates.withLock { $0[place].1.finish() }
    }
}

/// A print of the one service that is not Apple's.
private struct Print: Sendable {
    var runs: Int
    var lastExit = LastExit.code(1)
}

/// An engine with the one service and so many of Apple's.
private func services(
    on time: PretendTime, apples: Int, asked: Asked,
    print: @escaping @Sendable (Double) -> Print
) async throws -> EngineTrial {
    try await EngineTrial(
        time: time,
        changing: { mac in
            mac.userServices = PretendReader {
                [
                    Service(
                        label: loom.label, domain: loom.domain, processID: nil,
                        lastExit: print(time.now.elapsed / .seconds(1)).lastExit,
                        program: "/bin/zsh", arguments: ["zsh", "\(home)/bin/loom.sh"],
                        startsOnDemand: true)
                ]
            }
            mac.systemServices = PretendReader(
                (0..<apples).map {
                    Service(
                        label: "com.apple.\(10 + $0)", domain: .system, processID: nil,
                        lastExit: .code(0), program: "/usr/libexec/shuttled", arguments: [],
                        startsOnDemand: true)
                })
            mac.serviceDetail = PretendServiceDetailReader { label, _ in
                asked.add(label)
                if label == loom.label {
                    let now = print(time.now.elapsed / .seconds(1))
                    return ServiceDetail(
                        definition: loomFile, state: "not running", program: "/bin/zsh",
                        runs: now.runs, lastExit: now.lastExit)
                }
                return ServiceDetail(
                    definition: nil, state: "not running", program: nil, runs: 4,
                    lastExit: .code(0))
            }
            mac.definitions = PretendDefinitionReader([
                loomFile: ServiceDefinition(times: [.init(minute: 0, hour: 2)])
            ])
        })
}

/// The list of services of a view on an engine, followed until the trial ends.
@MainActor
private final class Trial {
    let engine: EngineTrial
    let session: HogsSession
    let shown = Shown()
    let actions = PretendFileActions()
    let asked = Asked()
    let pauses = Pauses()
    private var following: Task<Void, Never>?

    init(
        apples: Int = 2, print: @escaping @Sendable (Double) -> Print = { _ in Print(runs: 1) }
    ) async throws {
        let time = PretendTime()
        let engine = try await services(on: time, apples: apples, asked: asked, print: print)
        self.engine = engine
        session = HogsSession(
            AppEngine { engine.engine }, actions: actions, clock: { clock },
            date: { time.now.date }, pause: { [pauses] in await pauses.wait($0) },
            show: { [shown] in shown.all.append($0) })
        await engine.run(for: .seconds(1))
        session.choose(HogsList.services)
        follow()
        try await wait { shown.list != nil }
    }

    func follow() {
        following = Task { [session] in await session.follow() }
    }

    func rest() async {
        following?.cancel()
        await following?.value
    }

    func wait(until isSo: () -> Bool) async throws {
        while !isSo() { try await Task.sleep(for: .milliseconds(5)) }
    }

    func press(_ stop: ServiceStop) { session.take(.press(stop)) }

    var rows: [HogsContent.ServiceRow] {
        (shown.list?.items ?? []).compactMap {
            if case .service(let row) = $0 { row } else { nil }
        }
    }

    var opened: HogsContent.OpenedService? {
        (shown.list?.items ?? []).lazy.compactMap {
            if case .detail(let opened) = $0 { opened } else { nil }
        }.first
    }

    /// Those of Apple's that stand in the list, with their runs.
    var apples: [String] { rows.filter { $0.owner == .apple }.map(\.runs) }
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func theServicesAreListedWithTheirCount() async throws {
    let trial = try await Trial()

    #expect(trial.shown.list?.headline == "3 services, 1 failing")
    #expect(trial.rows.map(\.name) == ["com.acme.loom"])
    await trial.rest()
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func aPressOpensAServiceAndASecondFoldsIt() async throws {
    let trial = try await Trial()

    trial.press(.service(loom))
    try await trial.wait { trial.opened?.starts == "every night at 02:00" }
    #expect(trial.opened?.definedIn == "~/Library/LaunchAgents/com.acme.loom.plist")

    trial.press(.service(loom))
    #expect(trial.opened == nil)

    trial.press(.service(loom))
    trial.session.take(.fold)
    #expect(trial.opened == nil)
    await trial.rest()
}

/// Done when: the path is on the pretend clipboard, and the button reads `Copied` for 2 seconds.
@MainActor
@Test(.timeLimit(.minutes(2)))
func copyPathPutsThePathOnTheClipboardAndReadsCopiedForTwoSeconds() async throws {
    let trial = try await Trial()
    trial.press(.service(loom))
    try await trial.wait { trial.opened?.starts.isEmpty == false }

    trial.press(.copy(loom))

    #expect(trial.actions.clipboard == loomFile)
    #expect(trial.opened?.copyTitle == "Copied")
    #expect(trial.actions.shown.isEmpty)
    try await trial.wait { trial.pauses.durations.count == 1 }
    #expect(trial.pauses.durations == [.seconds(2)])
    trial.pauses.end(0)
    try await trial.wait { trial.opened?.copyTitle == "Copy path" }
    await trial.rest()
}

/// A second press counts its own two seconds: the pause of the first ends nothing.
@MainActor
@Test(.timeLimit(.minutes(2)))
func aSecondCopyReadsCopiedForItsOwnTime() async throws {
    let trial = try await Trial()
    trial.press(.service(loom))
    try await trial.wait { trial.opened?.starts.isEmpty == false }
    trial.press(.copy(loom))
    trial.press(.copy(loom))
    try await trial.wait { trial.pauses.durations.count == 2 }

    trial.pauses.end(0)
    await trial.session.copied(1)

    #expect(trial.opened?.copyTitle == "Copied")
    trial.pauses.end(1)
    try await trial.wait { trial.opened?.copyTitle == "Copy path" }
    await trial.rest()
}

@MainActor
@Test(.timeLimit(.minutes(2)))
func showInFinderShowsTheFileThere() async throws {
    let trial = try await Trial()
    trial.press(.service(loom))
    try await trial.wait { trial.opened?.path != nil }

    trial.press(.finder(loom))

    #expect(trial.actions.shown == [loomFile])
    #expect(trial.actions.clipboard == nil)
    await trial.rest()
}

/// The runs of Apple's are asked for only of the rows that are shown, and each once.
@MainActor
@Test(.timeLimit(.minutes(2)))
func theRunsOfApplesAreReadOnceAndOnlyOfTheRowsShown() async throws {
    let trial = try await Trial(apples: 8)
    #expect(trial.asked.ofApples.isEmpty)

    trial.press(.group(.apple))
    try await trial.wait { trial.apples == Array(repeating: "4", count: 5) }
    await trial.session.settled()
    #expect(trial.asked.ofApples == (10..<15).map { "com.apple.\($0)" })

    trial.press(.more(.apple))
    try await trial.wait { trial.apples == Array(repeating: "4", count: 8) }
    await trial.session.settled()
    #expect(trial.asked.ofApples == (10..<18).map { "com.apple.\($0)" })

    trial.press(.group(.apple))
    #expect(trial.apples.isEmpty)
    trial.press(.group(.apple))
    #expect(trial.apples == Array(repeating: "4", count: 8))
    await trial.session.settled()
    #expect(trial.asked.ofApples.count == 8)
    await trial.rest()
}

/// What was opened, unfolded or made long is dropped when the view is left.
@MainActor
@Test(.timeLimit(.minutes(2)))
func leavingTheViewFoldsAllAgain() async throws {
    let trial = try await Trial(apples: 8)
    let items = trial.shown.list?.items
    trial.press(.service(loom))
    trial.press(.group(.apple))
    trial.press(.more(.apple))
    try await trial.wait { trial.apples == Array(repeating: "4", count: 8) }
    await trial.session.settled()
    await trial.rest()

    trial.session.leave()
    trial.follow()
    try await trial.wait { trial.shown.list?.items.count == items?.count }

    #expect(trial.shown.list?.items.map(\.id) == items?.map(\.id))
    trial.press(.group(.apple))
    try await trial.wait { trial.apples == Array(repeating: "4", count: 5) }
    await trial.session.settled()
    #expect(trial.asked.ofApples.count == 13)
    await trial.rest()
}

/// Done when: a pretend service that fails on each run reads *failing* and `3 of 3 runs since` its first day, and
/// after a pretend login, at which macOS's count starts again, the count goes on.
@MainActor
@Test(.timeLimit(.minutes(2)))
func aServiceThatFailsOnEachRunSaysHowManyOfItsRunsFailedSinceTheFirstDay() async throws {
    // It runs once an hour. After three runs comes a login.
    let trial = try await Trial { time in
        Print(runs: time < 12_600 ? Int(time / 3_600) : Int((time - 12_600) / 3_600))
    }
    trial.press(.service(loom))

    await trial.engine.run(for: .seconds(3 * 3_600 + 30))
    try await trial.wait { trial.opened?.failed.hasPrefix("3 of 3 runs since ") == true }
    #expect(trial.rows.first?.stateWords == "failing")
    #expect(trial.rows.first?.runs == "3")

    await trial.engine.run(for: .seconds(2 * 3_600))
    try await trial.wait { trial.opened?.failed.hasPrefix("4 of 4 runs since ") == true }
    #expect(trial.rows.first?.runs == "4")
    await trial.rest()
}

/// Done when: five failed starts in ten minutes read *crash-looping*, the row stands first, and the sidebar shows
/// *warn*.
@MainActor
@Test(.timeLimit(.minutes(2)))
func fiveFailedStartsInTenMinutesReadCrashLoopingFirstAndWarnInTheSidebar() async throws {
    let trial = try await Trial { time in Print(runs: 1 + Int(time / 60)) }

    await trial.engine.run(for: .seconds(420))
    try await trial.wait { trial.rows.first?.stateWords == "crash-looping" }

    #expect(trial.shown.list?.items.first?.id == .stop(.service(loom)))
    #expect(trial.shown.list?.headline == "3 services, 1 crash-looping")
    let window = WindowContent(await trial.engine.engine.overview, clock: clock)
    #expect(window.mark(of: .hogs) == .warn)
    await trial.rest()
}
