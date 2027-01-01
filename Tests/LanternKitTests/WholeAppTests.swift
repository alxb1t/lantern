import Foundation
import LanternPretend
import Synchronization
import Testing

@testable import LanternKit

// The finished app on a pretend Mac, through to what the popover, the window, the icon and the four views say (plan 07).
// What each view does by itself has its own tests: here they are held against one another.

private let clock = ClockStyle(has24Hours: true, timeZone: .gmt)

/// How one of the views stands.
private enum Stand: Sendable { case ok, watch, warn }

/// A Mac on which a test says how Hogs, Disk and Health stand, and whether the load can be read.
private final class Told: Sendable {
    private struct Values {
        var hogs = Stand.ok
        var disk = Stand.ok
        var health = Stand.ok
        var load: Double? = 2
    }
    private let values = Mutex(Values())

    var hogs: Stand {
        get { values.withLock(\.hogs) }
        set { values.withLock { $0.hogs = newValue } }
    }
    var disk: Stand {
        get { values.withLock(\.disk) }
        set { values.withLock { $0.disk = newValue } }
    }
    var health: Stand {
        get { values.withLock(\.health) }
        set { values.withLock { $0.health = newValue } }
    }
    var load: Double? {
        get { values.withLock(\.load) }
        set { values.withLock { $0.load = newValue } }
    }

    /// A service of the pretend system that is well, fails, or starts again every half minute and fails each time. The
    /// free part of the disk and the pressure on the memory.
    func apply(to mac: inout Mac, at time: PretendTime) {
        mac.userServices = PretendReader(nil)
        mac.systemServices = PretendReader {
            [
                Service(
                    label: "com.acme.loomd", domain: .system, processID: nil,
                    lastExit: self.hogs == .ok ? .code(0) : .code(1), program: nil, arguments: [],
                    startsOnDemand: nil)
            ]
        }
        mac.serviceDetail = PretendServiceDetailReader { _, _ in
            ServiceDetail(
                definition: nil, state: "not running", program: nil,
                runs: self.hogs == .warn ? Int(time.now.elapsed / .seconds(30)) : 1,
                lastExit: self.hogs == .ok ? .code(0) : .code(1))
        }
        mac.disk = PretendReader {
            let free = [Stand.ok: 50_000, .watch: 8_000, .warn: 4_000][self.disk]!
            return Disk(bytes: 100_000, freeBytes: free)
        }
        mac.pressure = PretendReader {
            [Stand.ok: MemoryPressure.normal, .watch: .warning, .warn: .critical][self.health]!
        }
    }
}

/// The four views as the window has them, open until the test closes them.
@MainActor
private final class Views {
    private(set) var load: LoadContent?
    private(set) var hogs: HogsContent?
    private(set) var disk: DiskContent?
    private(set) var health: HealthContent?
    private var following: [Task<Void, Never>] = []

    init(_ engine: Engine) async {
        let app = AppEngine { engine }
        let loads = LoadSession(app, clock: { clock }, show: { [weak self] in self?.load = $0 })
        let hogsSession = HogsSession(
            app, clock: { clock }, show: { [weak self] in self?.hogs = $0 })
        let disks = DiskSession(app, clock: { clock }, show: { [weak self] in self?.disk = $0 })
        let healths = HealthSession(
            app, clock: { clock }, show: { [weak self] in self?.health = $0 })
        // Both lists of Hogs are wanted: the processes are asked for first, and stay.
        following = [
            Task { await loads.follow() }, Task { await hogsSession.follow() },
            Task { await disks.follow() }, Task { await healths.follow() },
        ]
        await wait("the four views") {
            self.load != nil && self.hogs?.processes != nil && self.disk != nil
                && self.health != nil
        }
        hogsSession.choose(.services)
        await wait("the services") { self.hogs?.services != nil }
    }

    /// Waits until this is so, and says what it waited for when it does not come.
    func wait(_ what: String, until isSo: () -> Bool) async {
        let end = ContinuousClock.now + .seconds(60)
        while !isSo() {
            guard ContinuousClock.now < end else {
                Issue.record("Waited in vain for \(what)")
                return
            }
            try? await Task.sleep(for: .milliseconds(5))
        }
    }

    func close() async {
        for task in following { task.cancel() }
        for task in following { await task.value }
    }
}

/// An engine on that Mac, with one program that works.
private func engine(
    _ told: Told, onMains: Bool, changing: @Sendable (inout Mac) -> Void
) async throws -> EngineTrial {
    let time = PretendTime()
    return try await EngineTrial(
        time: time, load: { _ in told.load }, onMains: { _ in onMains },
        processes: { time in
            [PretendProgram(id: 20, path: "/opt/acme/bin/loom", cores: 0.5)].running(at: time)
        },
        changing: { mac in
            told.apply(to: &mac, at: time)
            changing(&mac)
        })
}

/// The engine of the app with the rule of its icon.
@MainActor
private final class WholeApp {
    let trial: EngineTrial
    private var rule = IconRule()

    init(
        _ told: Told = Told(), onMains: Bool = true,
        changing: @Sendable (inout Mac) -> Void = { _ in }
    ) async throws {
        trial = try await engine(told, onMains: onMains, changing: changing)
    }

    func run(for seconds: Double) async {
        var next = rule
        for change in await trial.told(in: .seconds(seconds)) {
            await next.follow(change, of: trial.engine)
        }
        rule = next
    }

    var icon: MenuBarIcon { rule.icon }
    var popover: PopoverContent {
        get async { PopoverContent(await trial.engine.overview, clock: clock) }
    }
    var window: WindowContent {
        get async { WindowContent(await trial.engine.overview, clock: clock) }
    }
}

extension WindowContent {
    fileprivate var marks: [Topic: Status] {
        Dictionary(
            uniqueKeysWithValues: Topic.allCases.compactMap { view in
                mark(of: view).map { (view, $0) }
            })
    }
}

extension PopoverContent {
    fileprivate var statuses: [Topic: Status] {
        Dictionary(
            uniqueKeysWithValues: rows.compactMap { row in row.status.map { (row.view, $0) } })
    }
}

/// What a view says of its own state.
@MainActor
private func status(of view: Topic, in views: Views) -> Status? {
    switch view {
    case .load: views.load?.figure?.mark
    case .hogs:
        views.hogs?.services.map { list in
            list.headline.contains("crash-looping")
                ? .warn : list.headline.contains("failing") ? .watch : .ok
        }
    case .disk: views.disk?.panel.map { $0.status ?? .ok }
    case .health: views.health?.rows.compactMap(\.status).max()
    }
}

extension Told {
    fileprivate func set(_ view: Topic, to stand: Stand) {
        switch view {
        case .hogs: hogs = stand
        case .disk: disk = stand
        case .health: health = stand
        case .load: break
        }
    }
}

/// Long enough for a crash loop, and for a reading of the health.
private let untilAllIsSeen = 3_660.0

@MainActor
@Test(.timeLimit(.minutes(2)), arguments: [Topic.hogs, .disk, .health])
func aWarningInOneViewMarksTheIconAndTheLineCountsIt(view: Topic) async throws {
    let told = Told()
    let app = try await WholeApp(told)
    await app.run(for: 600)
    #expect(app.icon == MenuBarIcon(look: .calm))

    told.set(view, to: .warn)
    await app.run(for: untilAllIsSeen)

    #expect(app.icon == MenuBarIcon(look: .calm, isMarked: true))
    #expect(await app.popover.line == "One warning.")
    #expect(await app.popover.statuses[view] == .warn)
    #expect(await app.window.marks == [view: .warn])
    let views = await Views(app.trial.engine)
    #expect(status(of: view, in: views) == .warn)
    await views.close()
}

@MainActor
@Test(.timeLimit(.minutes(2))) func theLineCountsTheViewsAtWarnOneTwoAndThree() async throws {
    let told = Told()
    let app = try await WholeApp(told)
    await app.run(for: 600)
    #expect(await app.popover.line == "All quiet.")
    var warned: [Topic] = []

    for (view, line) in [
        (Topic.hogs, "One warning."), (.disk, "Two warnings."), (.health, "Three warnings."),
    ] {
        told.set(view, to: .warn)
        warned.append(view)
        await app.run(for: untilAllIsSeen)

        #expect(app.icon.isMarked)
        #expect(await app.popover.line == line)
        #expect(
            await app.window.marks == Dictionary(uniqueKeysWithValues: warned.map { ($0, .warn) }))
        let views = await Views(app.trial.engine)
        for view in warned { #expect(status(of: view, in: views) == .warn) }
        await views.close()
    }

    for view in warned { told.set(view, to: .ok) }
    await app.run(for: untilAllIsSeen)
    #expect(!app.icon.isMarked)
    #expect(await app.popover.line == "All quiet.")
    #expect(await app.window.marks == [:])
}

@MainActor
@Test(.timeLimit(.minutes(2))) func watchGivesNoMarkOnTheIcon() async throws {
    let told = Told()
    let app = try await WholeApp(told)
    await app.run(for: 600)
    for view in [Topic.hogs, .disk, .health] { told.set(view, to: .watch) }

    await app.run(for: untilAllIsSeen)

    #expect(app.icon == MenuBarIcon(look: .calm))
    #expect(await app.popover.line == "Three things to look at.")
    #expect(await app.window.marks == [.hogs: .watch, .disk: .watch, .health: .watch])
    let views = await Views(app.trial.engine)
    for view in [Topic.hogs, .disk, .health] { #expect(status(of: view, in: views) == .watch) }
    await views.close()
}

/// With all that was at *warn* before: no view has a state then, and what was read stays where it may (section 5).
@MainActor
@Test(.timeLimit(.minutes(2))) func withNoDataTheLanternIsOutEverywhereUntilTheNextReading()
    async throws
{
    let told = Told()
    for view in [Topic.hogs, .disk, .health] { told.set(view, to: .warn) }
    let app = try await WholeApp(told)
    await app.run(for: untilAllIsSeen)
    #expect(await app.popover.line == "Three warnings.")
    let views = await Views(app.trial.engine)
    let before = (hogs: views.hogs, disk: views.disk, health: views.health)

    // Three readings are missed. So little is told in it that no view can miss a change.
    told.load = nil
    await app.run(for: 240)
    await views.wait("no data") {
        views.load?.figure == nil && views.load?.chart.isLit == false
            && views.hogs?.processes?.isLit == false
    }

    #expect(app.icon.look == .noData)
    let popover = await app.popover
    #expect(popover.sign == .out)
    #expect(popover.line == "No reading yet.")
    #expect(popover.readTime == nil)
    #expect(popover.statuses == [:])
    #expect(popover.rows.map(\.value) == Array(repeating: [.soft("reading")], count: 4))
    #expect(popover.rows.map(\.side) == Array(repeating: .nothing, count: 4))
    let window = await app.window
    #expect(window.sign == .out)
    #expect(window.readTime == "No reading yet")
    #expect(window.marks == [:])
    // Load has its history and no list. The others show what they read last.
    #expect(views.load?.rows == [])
    #expect(views.load?.chart.loads.contains { $0 != nil } == true)
    // The services are read on: only their runs have grown.
    #expect(views.hogs?.services?.headline == before.hogs?.services?.headline)
    #expect(views.hogs?.processes?.rows.isEmpty == false)
    #expect(views.disk == before.disk)
    #expect(views.health == before.health)

    told.load = 2
    await app.run(for: 60)
    await views.wait("the data") {
        views.load?.figure != nil && views.hogs?.processes?.isLit == true
    }

    #expect(app.icon == MenuBarIcon(look: .calm, isMarked: true))
    #expect(await app.popover.sign == .lit)
    #expect(await app.popover.line == "Three warnings.")
    #expect(await app.window.marks == [.hogs: .warn, .disk: .warn, .health: .warn])
    await views.close()
}

/// The differences from one time to the next, in whole seconds.
private func gaps(_ times: [Double]) -> Set<Double> {
    Set(zip(times.dropFirst(), times).map { ($0 - $1).rounded() })
}

@MainActor
@Test(.timeLimit(.minutes(2))) func onBatteryTheLanternIsDimTheReadingsAreRareAndNoScanStarts()
    async throws
{
    let scanner = GateScanner(PretendFolderScanner())
    let loads = Times()
    let services = Times()
    let heat = Times()
    let time = Mutex<PretendTime?>(nil)
    @Sendable func now() -> Duration { time.withLock { $0?.now.elapsed ?? .zero } }
    let app = try await WholeApp(onMains: false) { mac in
        mac.folders = scanner
        let load = mac.load
        mac.load = PretendReader {
            loads.add(now())
            return load.read().value
        }
        let system = mac.systemServices
        mac.systemServices = PretendReader {
            services.add(now())
            return system.read().value
        }
        mac.heat = PretendReader {
            heat.add(now())
            return .nominal
        }
    }
    time.withLock { $0 = app.trial.time }
    await app.trial.engine.scan()
    await app.trial.engine.settle()
    // As with the popover or the window open.
    await app.trial.engine.setScreenOpen(true)

    // More than a day after that scan.
    await app.run(for: 25 * 3_600)

    #expect(gaps(loads.take()) == [300])
    #expect(gaps(services.take()) == [300])
    #expect(gaps(heat.take()) == [21_600])
    #expect(scanner.asked.count { $0 == KnownPlace.toolCaches.path(in: Mac.pretendHome) } == 1)

    #expect(app.icon == MenuBarIcon(look: .calm))
    let popover = await app.popover
    #expect(popover.sign == .dim)
    #expect(popover.isOnBattery)
    let window = await app.window
    #expect(window.sign == .dim)
    // The popover and the header of Load and of Health say the same.
    #expect(popover.readTime == window.readTime)
    #expect(window.readTime.hasSuffix(", on battery"))
    // The views show what was read, as on mains.
    let views = await Views(app.trial.engine)
    #expect(views.load?.figure?.number == "2.0")
    #expect(views.load?.chart.isLit == true)
    #expect(views.hogs?.processes?.isLit == true)
    #expect(views.disk?.header.hasPrefix("Scanned ") == true)
    #expect(views.health?.rows.count == 5)
    await views.close()
}
