import Dispatch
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

/// Holds back the first reading that comes to it, until the test lets it go.
private final class Gate: Sendable {
    private let isShut = Mutex(true)
    private let opening = DispatchSemaphore(value: 0)

    func pass() {
        let isFirst = isShut.withLock { isShut in
            defer { isShut = false }
            return isShut
        }
        if isFirst { opening.wait() }
    }

    func open() { opening.signal() }
}

/// Gives another definition at each reading, and holds back the first.
private final class HeldDefinitions: ServiceDefinitionReader {
    let gate = Gate()
    let read = Mutex(0)

    func read(_ path: String) -> Reading<ServiceDefinition> {
        let number = read.withLock { count in
            count += 1
            return count
        }
        gate.pass()
        return Reading(
            ServiceDefinition(runsAtLoad: number > 1, isKeptRunning: number == 1), how: "pretended")
    }

    var count: Int { read.withLock(\.self) }
}

/// A print of the one service that is not Apple's.
private struct Print: Sendable {
    var runs: Int
    var lastExit = LastExit.code(1)
}

/// An engine with the one service and so many of Apple's.
private func services(
    on time: PretendTime, apples: Int, asked: Asked,
    print: @escaping @Sendable (Double) -> Print, answers: @escaping @Sendable (String) -> Bool,
    patience: Duration,
    changing: @escaping @Sendable (inout Mac) -> Void
) async throws -> EngineTrial {
    try await EngineTrial(
        time: time, patience: patience,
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
            let checked = Mutex<Set<String>>([])
            mac.serviceDetail = PretendServiceDetailReader { label, _ in
                // Each of Apple's is printed once, at the first reading, to see that the system defines it. That is no
                // question for its runs.
                if label.hasPrefix("com.apple."),
                    checked.withLock({ $0.insert(label).inserted })
                {
                    return ServiceDetail(
                        definition: "/System/Library/LaunchDaemons/\(label).plist",
                        state: "not running", program: nil, runs: 4, lastExit: .code(0))
                }
                asked.add(label)
                guard answers(label) else { return nil }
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
            changing(&mac)
        })
}

/// The list of services of a view on an engine, followed until the trial ends.
@MainActor
private final class Trial {
    let engine: EngineTrial
    let session: HogsSession
    let shown = Shown()
    let actions = PretendFileActions()
    /// What was said to VoiceOver.
    let announcer = PretendAnnouncer()
    let asked = Asked()
    let pauses = Pauses()
    private var following: Task<Void, Never>?

    /// With `holdsTellings` the view's wait before it tells of counts lasts until the test ends it, as that of `Copied`
    /// does.
    init(
        apples: Int = 2, holdsTellings: Bool = false,
        print: @escaping @Sendable (Double) -> Print = { _ in Print(runs: 1) },
        answers: @escaping @Sendable (String) -> Bool = { _ in true },
        patience: Duration = .seconds(60),
        changing: @escaping @Sendable (inout Mac) -> Void = { _ in }
    ) async throws {
        let time = PretendTime()
        let engine = try await services(
            on: time, apples: apples, asked: asked, print: print, answers: answers,
            patience: patience, changing: changing)
        self.engine = engine
        session = HogsSession(
            AppEngine { engine.engine }, actions: actions, clock: { clock },
            date: { time.now.date },
            pause: { [pauses] duration in
                if holdsTellings || duration == .seconds(2) { await pauses.wait(duration) }
            },
            announce: { [announcer] in announcer.announce($0) },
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

    /// The view says that every row of Apple's that is in the list is on screen.
    func seeApples() {
        for row in rows where row.owner == .apple { session.take(.inSight(row.id)) }
    }

    var rows: [HogsContent.ServiceRow] {
        (shown.list?.items ?? []).compactMap {
            if case .service(let row) = $0 { row } else { nil }
        }
    }

    var opened: HogsContent.OpenedService? { shown.list?.opened }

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
    // Each pause begins on a thread of its own: the second copy waits until the pause of the first stands first.
    trial.press(.copy(loom))
    try await trial.wait { trial.pauses.durations.count == 1 }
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

/// Plan 14, D2: a path that was put on the clipboard is said, once for each press. Nothing else of the list is.
@MainActor
@Test(.timeLimit(.minutes(2)))
func aCopiedPathOfAServiceIsSaidAndNothingElseThatIsPressed() async throws {
    let trial = try await Trial()
    trial.press(.group(.apple))
    trial.press(.service(loom))
    try await trial.wait { trial.opened?.path != nil }
    trial.press(.finder(loom))
    trial.session.choose(HogsList.processes)
    trial.session.choose(HogsPeriod.week)
    trial.session.choose(HogsList.services)
    #expect(trial.announcer.said == [])

    trial.press(.copy(loom))
    #expect(trial.announcer.said == ["Path copied"])
    trial.press(.copy(loom))
    #expect(trial.announcer.said == ["Path copied", "Path copied"])
    // A press for a service that is not the opened one puts nothing on the clipboard.
    trial.session.take(.fold)
    trial.press(.copy(loom))
    #expect(trial.announcer.said.count == 2)
    await trial.rest()
}

/// The runs of Apple's are asked for only of the rows that are on screen, and each once.
@MainActor
@Test(.timeLimit(.minutes(2)))
func theRunsOfApplesAreReadOnceAndOnlyOfTheRowsShown() async throws {
    let trial = try await Trial(apples: 8)
    #expect(trial.asked.ofApples.isEmpty)

    trial.press(.group(.apple))
    trial.seeApples()
    try await trial.wait { trial.apples == Array(repeating: "4", count: 5) }
    await trial.session.settled()
    #expect(trial.asked.ofApples == (10..<15).map { "com.apple.\($0)" })

    trial.press(.more(.apple))
    trial.seeApples()
    try await trial.wait { trial.apples == Array(repeating: "4", count: 8) }
    await trial.session.settled()
    #expect(trial.asked.ofApples == (10..<18).map { "com.apple.\($0)" })

    trial.press(.group(.apple))
    #expect(trial.apples.isEmpty)
    trial.press(.group(.apple))
    trial.seeApples()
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
    trial.seeApples()
    try await trial.wait { trial.apples == Array(repeating: "4", count: 8) }
    await trial.session.settled()
    await trial.rest()

    trial.session.leave()
    trial.follow()
    try await trial.wait { trial.shown.list?.items.count == items?.count }

    #expect(trial.shown.list?.items.map(\.id) == items?.map(\.id))
    trial.press(.group(.apple))
    trial.seeApples()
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

/// Whether macOS gave none, or there is no engine to ask, the view says so where the list would stand.
@MainActor
@Test(.timeLimit(.minutes(2)))
func whenTheServicesAreNotGivenTheViewSaysThatTheyAreNotAvailable() async throws {
    let trial = try await Trial(changing: { mac in
        mac.userServices = PretendReader { nil }
        mac.systemServices = PretendReader { nil }
    })
    try await trial.wait { trial.shown.list?.headline == "not available" }
    #expect(trial.shown.list?.isNotGiven == true)
    #expect(trial.shown.list?.items.isEmpty == true)
    await trial.rest()

    // Also when the view is left and seen again.
    trial.session.leave()
    trial.follow()
    try await trial.wait { trial.session.content.services?.headline == "not available" }
    await trial.rest()

    struct Refused: Error {}
    let alone = HogsSession(AppEngine { throw Refused() }, clock: { clock }, show: { _ in })
    alone.choose(HogsList.services)
    let following = Task { await alone.follow() }
    while alone.content.services == nil { try await Task.sleep(for: .milliseconds(5)) }
    #expect(alone.content.services?.headline == "not available")
    following.cancel()
    await following.value
}

/// Before the first answer nothing is said of them.
@MainActor
@Test(.timeLimit(.minutes(2)))
func beforeTheFirstAnswerNothingIsSaidOfTheServices() async throws {
    let engine = try await EngineTrial()
    let shown = Shown()
    let session = HogsSession(
        AppEngine { engine.engine }, clock: { clock }, show: { shown.all.append($0) })
    session.choose(HogsList.services)
    let following = Task { await session.follow() }
    // It follows once it has told of the view with no list, and has asked the engine.
    while shown.all.isEmpty { try await Task.sleep(for: .milliseconds(5)) }
    try await Task.sleep(for: .milliseconds(50))

    #expect(session.content.services == nil)
    following.cancel()
    await following.value
}

/// With Apple's group shown in full, a view sees some twenty of its rows: those alone are asked for.
@MainActor
@Test(.timeLimit(.minutes(2)))
func onlyTheRowsOfApplesThatAreOnScreenAreAskedFor() async throws {
    let trial = try await Trial(apples: 600)
    // Until each of them has been printed once, to see that the system defines it: 20 at a reading.
    await trial.engine.run(for: .seconds(1_860))
    trial.press(.group(.apple))
    trial.press(.more(.apple))
    await trial.session.settled()
    let apples = trial.rows.filter { $0.owner == .apple }.map(\.id)
    #expect(apples.count == 600)
    let before = trial.asked.ofApples.count
    var asked: [String] { Array(trial.asked.ofApples.dropFirst(before)) }
    #expect(asked.isEmpty)

    let seen = apples[100..<120]
    for id in seen { trial.session.take(.inSight(id)) }
    await trial.session.settled()
    #expect(asked == seen.map(\.label))

    // It scrolls on by a row, and that one comes into sight.
    trial.session.take(.outOfSight(apples[100]))
    trial.session.take(.inSight(apples[120]))
    await trial.session.settled()
    #expect(asked == apples[100...120].map(\.label))
    #expect(trial.rows.filter { $0.runs == "4" && $0.owner == .apple }.count == 21)
    await trial.rest()
}

/// A row that goes out of sight before its turn came is not asked for.
@MainActor
@Test(.timeLimit(.minutes(2)))
func aRowThatIsScrolledPastIsNotAskedFor() async throws {
    let gate = Gate()
    let trial = try await Trial(
        apples: 3,
        answers: { label in
            if label == "com.apple.10" { gate.pass() }
            return true
        })
    trial.press(.group(.apple))
    trial.seeApples()
    let reading = trial.session.reading
    try await trial.wait { trial.asked.ofApples.count == 1 }

    trial.session.take(.outOfSight(ServiceID(label: "com.apple.11", domain: .system)))
    gate.open()
    await reading?.value

    #expect(trial.asked.ofApples == ["com.apple.10", "com.apple.12"])
    await trial.rest()
}

/// The view names every row that it shows: whose it is may change while it stays on screen, and it is Apple's only
/// from then on that its count is asked for.
@MainActor
@Test(.timeLimit(.minutes(2)))
func aRowThatIsNamedBeforeItIsListedAsApplesIsAskedForOnceItIs() async throws {
    let trial = try await Trial(apples: 3)
    let named = ServiceID(label: "com.apple.11", domain: .system)

    trial.session.take(.inSight(loom))
    trial.session.take(.inSight(named))
    await trial.session.settled()
    #expect(trial.asked.ofApples == [])

    trial.press(.group(.apple))
    try await trial.wait { trial.apples.count == 3 }
    await trial.session.settled()

    #expect(trial.asked.ofApples == [named.label])
    await trial.rest()
}

/// The rows of a view that was left are on no screen, also when it never says so.
@MainActor
@Test(.timeLimit(.minutes(2)))
func theRowsOfAViewThatWasLeftAreNoLongerTakenToBeOnScreen() async throws {
    let trial = try await Trial(apples: 3)
    trial.press(.group(.apple))
    trial.seeApples()
    await trial.session.settled()
    let before = trial.asked.ofApples.count
    #expect(before == 3)

    await trial.rest()
    trial.session.leave()
    let told = trial.shown.all.count
    trial.follow()
    try await trial.wait {
        trial.shown.all.count > told && trial.shown.list?.items.isEmpty == false
    }
    trial.press(.group(.apple))
    try await trial.wait { trial.apples.count == 3 }
    await trial.session.settled()

    #expect(trial.asked.ofApples.count == before)
    await trial.rest()
}

/// A print of Apple's that gives nothing is not asked for again while the list stays open: not when another row comes
/// into sight, nor at a reading of the services, nor at the next minute. A list that is opened anew asks again.
@MainActor
@Test(.timeLimit(.minutes(2)))
func aCountOfApplesThatGaveNothingIsNotAskedForWhileTheListStaysOpen() async throws {
    let trial = try await Trial(apples: 8, answers: { $0 != "com.apple.10" })
    var times: Int { trial.asked.ofApples.count { $0 == "com.apple.10" } }
    trial.press(.group(.apple))
    trial.seeApples()
    await trial.session.settled()
    #expect(trial.apples == ["", "4", "4", "4", "4"])
    #expect(times == 1)

    // It goes out of sight and comes back, others come into sight, and two minutes pass with their readings.
    trial.session.take(.outOfSight(ServiceID(label: "com.apple.10", domain: .system)))
    trial.press(.more(.apple))
    trial.seeApples()
    await trial.session.settled()
    await trial.engine.run(for: .seconds(120))
    await trial.session.settled()
    trial.seeApples()
    await trial.session.settled()
    #expect(trial.apples == ["", "4", "4", "4", "4", "4", "4", "4"])
    #expect(times == 1)

    // The group is folded and unfolded.
    trial.press(.group(.apple))
    trial.press(.group(.apple))
    trial.seeApples()
    await trial.session.settled()
    #expect(times == 2)

    // The other list is looked at, and this one again.
    trial.session.choose(HogsList.processes)
    trial.session.choose(HogsList.services)
    await trial.session.settled()
    trial.seeApples()
    await trial.session.settled()
    #expect(times == 3)

    // The view is left, or the window closed.
    await trial.rest()
    trial.session.leave()
    let told = trial.shown.all.count
    trial.follow()
    try await trial.wait { trial.shown.all.count > told && trial.shown.list != nil }
    trial.press(.group(.apple))
    trial.seeApples()
    await trial.session.settled()
    #expect(times == 4)
    await trial.rest()
}

/// A print that takes longer than the engine waits for it holds up the next question, which was then not asked: it is
/// asked when the late one has come.
@MainActor
@Test(.timeLimit(.minutes(2)))
func aLatePrintKeepsNoOtherRowFromItsCount() async throws {
    let gate = Gate()
    let trial = try await Trial(
        apples: 4,
        answers: { label in
            if label == "com.apple.10" { gate.pass() }
            return true
            // It holds for all that the engine reads: long enough for the list of the services on a slow Mac.
        }, patience: .seconds(6))
    defer { gate.open() }
    trial.press(.group(.apple))
    trial.seeApples()
    // The first one got no answer in time: it counts as one that gave nothing.
    try await trial.wait { !trial.session.unread.isEmpty }
    // Minutes pass with their readings, and the print is still out.
    await trial.engine.run(for: .seconds(180))

    #expect(trial.session.unread == [ServiceID(label: "com.apple.10", domain: .system)])
    #expect(trial.asked.ofApples == ["com.apple.10"])

    gate.open()
    await trial.session.settled()

    #expect(trial.apples == ["", "4", "4", "4"])
    #expect(trial.asked.ofApples == (10..<14).map { "com.apple.\($0)" })
    await trial.rest()
}

/// The list of a thousand rows is built for each telling, so the counts that come in one by one are not each told of.
@MainActor
@Test(.timeLimit(.minutes(2)))
func theCountsAsTheyComeInAreToldOfTogether() async throws {
    let gate = Gate()
    let trial = try await Trial(
        apples: 5, holdsTellings: true,
        answers: { label in
            if label == "com.apple.12" { gate.pass() }
            return true
        })
    trial.press(.group(.apple))
    trial.seeApples()
    let reading = trial.session.reading
    let told = trial.shown.all.count
    try await trial.wait { trial.asked.ofApples.count == 3 && trial.pauses.durations.count == 1 }
    #expect(trial.pauses.durations == [.milliseconds(500)])
    #expect(trial.shown.all.count == told)

    trial.pauses.end(0)
    try await trial.wait { trial.apples == ["4", "4", "", "", ""] }
    gate.open()
    await reading?.value

    #expect(trial.apples == Array(repeating: "4", count: 5))
    #expect(trial.shown.all.count == told + 2)
    for place in trial.pauses.durations.indices.dropFirst() { trial.pauses.end(place) }
    await trial.rest()
}

/// A telling that waits for more counts is dropped with the view.
@MainActor
@Test(.timeLimit(.minutes(2)))
func nothingIsToldAfterTheViewWasLeft() async throws {
    let gate = Gate()
    let trial = try await Trial(
        apples: 5, holdsTellings: true,
        answers: { label in
            if label == "com.apple.12" { gate.pass() }
            return true
        })
    trial.press(.group(.apple))
    trial.seeApples()
    let reading = trial.session.reading
    try await trial.wait { trial.asked.ofApples.count == 3 && trial.pauses.durations.count == 1 }
    let telling = trial.session.telling
    await trial.rest()

    trial.session.leave()
    let told = trial.shown.all.count
    trial.pauses.end(0)
    await telling?.value

    #expect(trial.shown.all.count == told)
    gate.open()
    await reading?.value
}

/// *Starts* that is answered after the service was folded, or opened anew, is not shown.
@MainActor
@Test(.timeLimit(.minutes(2)))
func aLateAnswerOfStartsIsNotShown() async throws {
    let definitions = HeldDefinitions()
    let trial = try await Trial(changing: { $0.definitions = definitions })
    trial.press(.service(loom))
    try await trial.wait { definitions.count == 1 }
    trial.press(.service(loom))
    trial.press(.service(loom))
    let told = trial.shown.all.count

    definitions.gate.open()
    try await trial.wait { trial.opened?.starts == "at login" }
    await trial.session.settled()

    #expect(definitions.count == 2)
    let starts = trial.shown.all.dropFirst(told).compactMap { $0.services?.opened?.starts }
    #expect(starts.allSatisfy { $0 == "" || $0 == "at login" })
    await trial.rest()
}

/// The reading of Apple's counts that goes on when the view is left is waited for and dropped: no other is asked for
/// meanwhile, and the next view reads them anew.
@MainActor
@Test(.timeLimit(.minutes(2)))
func leavingWhileTheCountsOfApplesAreReadDropsThem() async throws {
    let gate = Gate()
    let trial = try await Trial(
        apples: 3,
        answers: { label in
            if label == "com.apple.10" { gate.pass() }
            return true
        })
    trial.press(.group(.apple))
    trial.seeApples()
    try await trial.wait { trial.asked.ofApples.count == 1 }
    await trial.rest()
    trial.session.leave()
    let told = trial.shown.all.count
    trial.follow()
    // What the view is told anew: the rows that it names are of that.
    try await trial.wait {
        trial.shown.all.count > told && trial.shown.list?.items.isEmpty == false
    }
    trial.press(.group(.apple))
    trial.seeApples()

    #expect(trial.asked.ofApples == ["com.apple.10"])
    gate.open()
    try await trial.wait { trial.apples == ["4", "4", "4"] }
    await trial.session.settled()

    #expect(
        trial.asked.ofApples == ["com.apple.10", "com.apple.10", "com.apple.11", "com.apple.12"])
    await trial.rest()
}
