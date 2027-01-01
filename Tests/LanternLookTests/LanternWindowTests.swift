import AppKit
import LanternPretend
import Synchronization
import Testing

@testable import LanternKit
@testable import LanternLook

private nonisolated(unsafe) var isGuarded = false
private nonisolated(unsafe) var restarts = 0

/// AppKit may stop the loop of the main thread. The program that runs the tests is Swift's: it ends then, as with a
/// success and without a word, and the tests after that moment never run. So it goes on with the loop here. The end of the
/// tests comes from `Testing`, and is left alone.
func keepTheTestsGoing() {
    guard !isGuarded else { return }
    isGuarded = true
    atexit {
        let stack = Thread.callStackSymbols
        guard let exit = stack.firstIndex(where: { $0.contains(" exit + ") }),
            stack.indices.contains(exit + 1), stack[exit + 1].contains("libswift_Concurrency")
        else { return }
        while restarts < 1_000 {
            restarts += 1
            print("The loop of the tests was stopped, and goes on (\(restarts))")
            fflush(stdout)
            CFRunLoopRun()
        }
        // `make check` is red on a line that begins so.
        print("error: the loop of the tests was stopped \(restarts) times, and does not go on")
        fflush(stdout)
    }
}

extension SettingsSources {
    /// Those of a trial of the window: what is outside Lantern is pretend.
    @MainActor static func pretend(
        _ engine: Engine, notices: PretendNoticeCenter? = nil,
        chooser: PretendFolderChooser? = nil, login: PretendLoginItems? = nil,
        appearance: PretendAppAppearance? = nil
    ) -> SettingsSources {
        SettingsSources(
            store: engine.settings,
            login: StartAtLogin(
                login ?? PretendLoginItems(), settings: engine.settings,
                bundle: "/Applications/Lantern.app"),
            appearance: ChosenAppearance(
                appearance ?? PretendAppAppearance(), settings: engine.settings),
            notices: notices ?? PretendNoticeCenter(), chooser: chooser ?? PretendFolderChooser())
    }
}

/// What a pump of the loop knows of its work, and of the waits of the loop in one slice. Only the main thread reads
/// and writes it.
private final class Rest: @unchecked Sendable {
    var isWorkDone = false
    /// How often something ended a wait of the loop in the slice.
    var wakes = 0
    /// When the loop last went to wait, and when that wait ended.
    var since = ContinuousClock.now
    var woke = ContinuousClock.now
}

/// A window of the app with a folder of its own, on a pretend Mac.
@MainActor
private final class Trial {
    let folder: URL
    let engine: Engine
    let window: LanternWindow
    let memory: WindowMemory
    /// The clipboard and the Finder of the trial: no test reaches the real ones.
    let actions = PretendFileActions()
    private var reading: Task<Void, Never>?
    private let words = Words()
    @MainActor private final class Words { var all: [String] = [] }

    /// As after a new start it can go on with the place that another has kept.
    init(after other: Trial? = nil, mac: Mac = .pretend()) throws {
        keepTheTestsGoing()
        NSApplication.shared.setActivationPolicy(.accessory)
        folder = FileManager.default.temporaryDirectory.appending(
            path: "lantern-test-\(UUID().uuidString)")
        let engine = try Engine(mac: mac, folder: folder)
        self.engine = engine
        memory = WindowMemory(folder: other?.folder ?? folder)
        window = LanternWindow(
            engine: AppEngine { engine }, memory: memory, actions: actions,
            settings: .pretend(engine),
            say: { [words] in words.all.append($0) })
    }

    /// Has the engine read the Mac, as the app does.
    func read() {
        reading = Task { [engine] in await engine.run() }
    }

    var wordsSaid: [String] { words.all }
    /// The time of what is chosen on the chart of the Load view.
    var chosen: String? { window.loadContent?.selection?.title }

    /// Opens it, and waits until it is there.
    func open(_ view: Topic? = nil) async throws -> MainWindow {
        window.open(view)
        try await wait { window.window?.isVisible == true }
        return try #require(window.window)
    }

    /// Waits for what comes by itself. Where it does not come, the test ends here, with the line of the wait.
    func wait(
        from: String = #function, line: Int = #line, until isSo: @MainActor () async -> Bool
    ) async throws {
        try await tryUntil(
            "the wait at line \(line) of \(from)", within: .seconds(20), every: .milliseconds(10),
            until: isSo)
    }

    /// Waits until the engine reads as often as for a screen, or no longer, and the window says the same. What is waited
    /// for is asked anew in each round: what macOS says may change meanwhile.
    func wait(isFollowing: @autoclosure @MainActor () -> Bool, _ after: String) async throws {
        try await tryUntil(
            "\(after): the window follows as it should", within: .seconds(20),
            every: .milliseconds(10),
            state: {
                let shown = window.window
                return """
                    In the Dock: \(shown?.isMiniaturized ?? false), seen: \
                    \(String(describing: shown?.occlusionState))
                    """
            },
            until: {
                let open = await engine.openScreens
                return open == (isFollowing() ? 1 : 0) && window.isFollowing == isFollowing()
            })
    }

    /// Does this again and again until it has had its effect. Where it has none in its time, the test ends here.
    func send(
        _ name: String, until isDone: @MainActor () -> Bool, by act: @MainActor () throws -> Void
    ) async throws {
        try await tryUntil(
            "\(name) does nothing",
            state: {
                let shown = window.window
                return """
                    Chosen: \(chosen ?? "nothing"), key: \(shown?.isKeyWindow ?? false), app active: \
                    \(NSApplication.shared.isActive), keyboard: \(String(describing: shown?.firstResponder)) at \
                    \(String(describing: keyboardBox))
                    """
            },
            until: { isDone() }, by: act)
    }

    /// Where the stop that has the keyboard stands in the window, counted from its bottom left.
    var keyboardBox: CGRect? {
        let view = window.window?.firstResponder as? NSView
        return view.map { $0.convert($0.bounds, to: nil) }
    }

    /// The engine is over and its record closed before its folder goes.
    func end() async {
        reading?.cancel()
        window.window?.close()
        await reading?.value
        await engine.close()
        try? FileManager.default.removeItem(at: folder)
    }
}

extension Trial {
    private var items: [HogsContent.ServiceItem] {
        window.hogsContent?.services?.items ?? []
    }

    /// The detail of the opened service.
    var opened: HogsContent.OpenedService? { window.hogsContent?.services?.opened }

    /// The run counts of the rows of Apple's that are listed, empty for one that was not read.
    var runsOfApples: [String] {
        items.compactMap {
            if case .service(let row) = $0, row.owner == .apple { row.runs } else { nil }
        }
    }

    /// How many rows of Apple's are listed.
    var apples: Int {
        items.count { if case .service(let row) = $0 { row.owner == .apple } else { false } }
    }

    func isFolded(_ owner: ServiceOwner) -> Bool {
        items.contains {
            if case .group(let group) = $0 {
                group.owner == owner && !group.isUnfolded
            } else {
                false
            }
        }
    }
}

extension Mac {
    fileprivate static let failing = ServiceID(
        label: "com.acme.loom", domain: .user(Mac.pretendUser))
    fileprivate static let failingFile = "/Library/LaunchAgents/com.acme.loom.plist"

    /// A service that is not Apple's and whose last run failed, and so many of Apple's that are well.
    fileprivate static func withAFailingService(apples: Int) -> Mac {
        .pretend(
            userServices: [
                Service(
                    label: failing.label, domain: failing.domain, processID: nil,
                    lastExit: .code(1), program: "/opt/acme/bin/loom",
                    arguments: ["loom"], startsOnDemand: true)
            ],
            systemServices: (0..<apples).map {
                Service(
                    label: "com.apple.\(10 + $0)", domain: .system, processID: nil,
                    lastExit: .code(0), program: "/usr/libexec/shuttled", arguments: [],
                    startsOnDemand: true)
            },
            serviceDetails: Dictionary(
                uniqueKeysWithValues: (0..<apples).map {
                    (
                        "com.apple.\(10 + $0)",
                        ServiceDetail(
                            definition: "/System/Library/LaunchDaemons/com.apple.\(10 + $0).plist",
                            state: "not running", program: nil, runs: 4, lastExit: .code(0))
                    )
                }
            ).merging([
                failing.label: ServiceDetail(
                    definition: failingFile, state: "not running", program: "/opt/acme/bin/loom",
                    runs: 3, lastExit: .code(1))
            ]) { first, _ in first },
            definitions: [failingFile: ServiceDefinition(runsAtLoad: true)])
    }
}

/// A pretend Mac with a few of the known places and four projects. The Downloads are refused, and it counts how often
/// they were asked for.
private final class CountedFolders: FolderScanner {
    static let caches = KnownPlace.toolCaches.path(in: Mac.pretendHome)
    private static let code = "\(Mac.pretendHome)/Developer"
    private let downloads = Mutex(0)
    private let inner: PretendFolderScanner

    init() {
        let used = FolderAnswer.read(
            FolderUse(bytes: 2_000_000_000, lastUsed: Date(timeIntervalSince1970: 1_700_000_000)))
        inner = PretendFolderScanner(
            [
                Self.caches: used, KnownPlace.downloads.path(in: Mac.pretendHome): .notAllowed,
                Self.code: used,
            ],
            projects: [
                Self.code: (1...4).map {
                    DependencyProject(
                        path: "\(Self.code)/loom-\($0)", folders: 1, bytes: $0 * 1_000,
                        lastTouched: nil)
                }
            ])
    }

    var downloadsAsked: Int { downloads.withLock(\.self) }

    func measure(_ path: String, goesOn: () -> Bool) -> FolderAnswer? {
        if path == KnownPlace.downloads.path(in: Mac.pretendHome) { downloads.withLock { $0 += 1 } }
        return inner.measure(path, goesOn: goesOn)
    }

    func projects(in codeFolder: String, goesOn: () -> Bool) -> [DependencyProject]? {
        inner.projects(in: codeFolder, goesOn: goesOn)
    }

    func isFolder(_ path: String) -> Bool { inner.isFolder(path) }
}

/// A window that says when it would be dragged, and stays where it is.
private final class DraggedWindow: MainWindow {
    private(set) var drags = 0
    override func performDrag(with event: NSEvent) { drags += 1 }

    /// Presses the button of the pointer here, counted from the top left, moves it a little and lets it go.
    func drag(x: Double, y: Double) async throws {
        let start = CGPoint(x: x, y: frame.height - y)
        for (type, moved) in [
            (NSEvent.EventType.leftMouseDown, 0.0), (.leftMouseDragged, 5), (.leftMouseDragged, 20),
            (.leftMouseUp, 20),
        ] {
            sendEvent(
                try #require(
                    NSEvent.mouseEvent(
                        with: type, location: CGPoint(x: start.x + moved, y: start.y),
                        modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                        windowNumber: windowNumber, context: nil, eventNumber: 0, clickCount: 1,
                        pressure: type == .leftMouseUp ? 0 : 1)))
            // Each comes to the app in a turn of its own.
            try await Task.sleep(for: .milliseconds(20))
        }
    }
}

extension OnScreen {
    @MainActor @Suite struct LanternWindowTests {
        @Test(.timeLimit(.minutes(1)))
        func aRowOpensItOnItsView() async throws {
            let trial = try Trial()
            defer { await trial.end() }

            let window = try await trial.open(.disk)
            #expect(trial.wordsSaid == ["The window shows Disk"])
            #expect(window.canBecomeKey)
            #expect(window.styleMask.contains(.resizable))

            // It is open: it only goes to the other view.
            _ = try await trial.open(.health)
            #expect(trial.wordsSaid.last == "The window shows Health")
            #expect(trial.window.window === window)
        }

        /// Plan 12, *The window*: after a close the window, its model and its hosting view are gone. The next opening has
        /// them anew, where the window stood, with the view it showed and the choices of each view.
        @Test(.timeLimit(.minutes(1)))
        func closedItIsLetGoAndOpensAgainWithItsPlaceItsViewAndItsChoices() async throws {
            let trial = try Trial(mac: .pretend(folders: CountedFolders()))
            defer { await trial.end() }
            _ = try await trial.open(.disk)
            try await trial.wait { trial.window.diskContent != nil }
            trial.window.diskSession.take(.rescan)
            try await trial.wait { trial.window.diskContent?.dependencies != nil }
            trial.window.diskSession.take(.sort(.untouched))
            _ = try await trial.open(.hogs)
            trial.window.hogsSession.choose(HogsPeriod.week)
            trial.window.hogsSession.choose(HogsList.services)
            try await trial.wait { trial.window.hogsContent?.list == .services }

            weak var window: MainWindow?
            weak var model: WindowModel?
            weak var views: NSView?
            let frame = CGRect(x: 60, y: 70, width: 800, height: 600)
            // What is taken of the three here is let go here too: nothing of the test holds them.
            autoreleasepool {
                let shown = trial.window.window
                shown?.setFrame(frame, display: true)
                window = shown
                model = trial.window.model
                views = shown?.contentView
                #expect(shown != nil && model != nil && views != nil)
                // Command-W, and its button, do this.
                shown?.performClose(nil)
            }
            #expect(!trial.window.isOpen)
            #expect(trial.window.window == nil)
            #expect(trial.window.model == nil)

            try await tryUntil(
                "what is closed to be let go", within: .seconds(20), every: .milliseconds(10),
                state: {
                    "Still there: window \(window != nil), model \(model != nil), views \(views != nil)"
                },
                until: { window == nil && model == nil && views == nil })

            let again = try await trial.open()
            #expect(again.frame == frame)
            #expect(trial.wordsSaid.last == "The window shows Hogs")
            try await trial.wait { trial.window.hogsContent != nil }
            #expect(trial.window.hogsContent?.list == .services)
            #expect(trial.window.hogsContent?.period == .week)
            _ = try await trial.open(.disk)
            try await trial.wait { trial.window.diskContent?.dependencies != nil }
            #expect(trial.window.diskContent?.dependencies?.sort == .untouched)
        }

        /// Opened again in the same turn as it was closed, there is a new window, and the letting go of the old one does
        /// not take it.
        @Test(.timeLimit(.minutes(1)))
        func openedAtOnceAfterACloseTheNewWindowStays() async throws {
            let trial = try Trial()
            defer { await trial.end() }
            weak var old: MainWindow?
            do {
                let window = try await trial.open(.health)
                old = window
                window.performClose(nil)
            }
            trial.window.open()

            try await trial.wait { trial.window.window?.isVisible == true }
            try await wait(for: "the closed window to be let go") { old == nil }
            let new = try #require(trial.window.window)
            #expect(new.isVisible)
            #expect(new.contentView != nil)
            let delegate: AnyObject? = new.delegate
            #expect(delegate === trial.window)
            #expect(trial.window.isOpen)
            try await trial.wait(isFollowing: true, "opened at once")
        }

        @Test(.timeLimit(.minutes(1)))
        func closedItAsksForNothingAndOpensAgainAsItWas() async throws {
            let trial = try Trial()
            defer { await trial.end() }

            let window = try await trial.open(.hogs)
            try await trial.wait(isFollowing: true, "opened")
            window.setFrame(CGRect(x: 60, y: 70, width: 800, height: 600), display: true)
            #expect(try buttons(of: window).map(\.minY) == [18, 18, 18])
            // Command-W, and its button, do this.
            window.performClose(nil)
            #expect(!window.isVisible)
            #expect(!trial.window.isOpen)
            try await trial.wait(isFollowing: false, "closed")

            let again = try await trial.open()
            // A new one, at the place of the old (plan 12, D16).
            #expect(again !== window)
            #expect(again.frame == CGRect(x: 60, y: 70, width: 800, height: 600))
            #expect(trial.wordsSaid.last == "The window shows Hogs")
            try await trial.wait(isFollowing: true, "opened again")
            again.layoutIfNeeded()
            #expect(try buttons(of: again).map(\.minY) == [18, 18, 18])
        }

        @Test(.timeLimit(.minutes(1)))
        func aNewStartHasTheSizeThePlaceAndTheViewOfTheLast() async throws {
            let first = try Trial()
            defer { await first.end() }
            let frame = CGRect(x: 40, y: 150, width: 700, height: 500)
            try await first.open(.health).setFrame(frame, display: true)
            first.window.window?.performClose(nil)

            let second = try Trial(after: first)
            defer { await second.end() }
            let window = try await second.open()
            #expect(window.frame == frame)
            #expect(second.wordsSaid == ["The window shows Health"])
        }

        @Test(.timeLimit(.minutes(1)))
        func theLoadViewIsFollowedOnlyWhileItIsSeen() async throws {
            let trial = try Trial()
            defer { await trial.end() }
            let window = try await trial.open(.load)
            try await trial.wait { trial.window.loadContent != nil }
            #expect(trial.window.isFollowingLoad)

            _ = try await trial.open(.disk)
            #expect(!trial.window.isFollowingLoad)
            _ = try await trial.open(.load)
            #expect(trial.window.isFollowingLoad)

            window.performClose(nil)
            #expect(!trial.window.isFollowingLoad)
        }

        /// A choice is made by a click and moved and cleared by the keys. Each is sent until it does something: the view
        /// takes them soon after it is there. One that does nothing is named, and the next one is tried all the same.
        @Test(.timeLimit(.minutes(1)))
        func aClickOnTheChartChoosesAndTheKeysMoveAndClear() async throws {
            let trial = try Trial()
            defer { await trial.end() }
            let window = try await trial.open(.load)
            window.makeKey()
            try await trial.wait { trial.window.loadContent != nil }
            let session = trial.window.loadSession

            // In the middle of the chart's height, well inside its plot.
            try await trial.send(
                "a click on the chart", until: { trial.chosen != nil },
                by: { try click(window, x: 400, y: 180) })
            if trial.chosen == nil { session.take(.bar(100)) }
            for (name, characters, code) in [
                ("Left", "\u{F702}", UInt16(123)), ("Right", "\u{F703}", 124),
            ] {
                let before = trial.chosen
                try await trial.send(
                    name, until: { trial.chosen != before },
                    by: { try press(window, characters, code: code) })
            }
            try await trial.send(
                "Escape on the chart", until: { trial.chosen == nil },
                by: { try press(window, "\u{1B}", code: 53) })

            // Escape clears also when the keyboard is at the sidebar: it is that of the button `Clear`.
            session.take(.bar(100))
            try await trial.wait { trial.chosen != nil }
            try click(window, x: 110, y: 96)
            try await trial.wait { trial.memory.place.view == .hogs }
            try click(window, x: 110, y: 66)
            try await trial.wait { trial.memory.place.view == .load }
            session.take(.bar(100))
            try await trial.send(
                "Escape in the sidebar", until: { trial.chosen == nil },
                by: { try press(window, "\u{1B}", code: 53) })
        }

        /// Tab goes on from the views to the settings and to the chart, and Shift-Tab back.
        @Test(.timeLimit(.minutes(1)))
        func tabReachesTheChartAndGoesBack() async throws {
            let trial = try Trial()
            defer { await trial.end() }
            let window = try await trial.open(.load)
            window.makeKey()
            // The sidebar has the keyboard soon after the window is there.
            try await trial.wait {
                trial.window.loadContent != nil && window.firstResponder !== window
            }

            for name in ["Tab from the views", "Tab from the settings"] {
                let before = window.firstResponder
                try await trial.send(
                    name, until: { window.firstResponder !== before },
                    by: { try press(window, "\t", code: 48) })
            }
            try await trial.send(
                "Left after Tab", until: { trial.chosen != nil },
                by: { try press(window, "\u{F702}", code: 123) })

            for name in ["Shift-Tab from the chart", "Shift-Tab from the settings"] {
                let before = window.firstResponder
                try await trial.send(
                    name, until: { window.firstResponder !== before },
                    by: { try press(window, "\u{19}", code: 48, .shift) })
            }
            try await trial.send(
                "Down after Shift-Tab", until: { trial.memory.place.view != .load },
                by: { try press(window, "\u{F701}", code: 125) })
        }

        /// The chart has the keyboard when the window is closed. Opened again, the arrows go from view to view.
        @Test(.timeLimit(.minutes(1)))
        func openedAgainTheSidebarHasTheKeyboard() async throws {
            let trial = try Trial()
            defer { await trial.end() }
            let window = try await trial.open(.load)
            window.makeKey()
            try await trial.wait { trial.window.loadContent != nil }
            try await trial.send(
                "a click on the chart", until: { trial.chosen != nil },
                by: { try click(window, x: 400, y: 180) })
            // Left moves what is chosen only while the chart has the keyboard.
            let before = trial.chosen
            try await trial.send(
                "Left", until: { trial.chosen != before },
                by: { try press(window, "\u{F702}", code: 123) })

            window.performClose(nil)
            let again = try await trial.open()
            again.makeKey()
            try await trial.wait { trial.window.loadContent != nil }

            try await trial.send(
                "Down after the second opening", until: { trial.memory.place.view != .load },
                by: { try press(again, "\u{F701}", code: 125) })
        }

        /// Not when the window is only out of sight. What the view said is dropped with it.
        @Test(.timeLimit(.minutes(1)))
        func theChoiceIsGoneWhenTheViewIsLeftOrTheWindowClosed() async throws {
            let trial = try Trial()
            defer { await trial.end() }
            let window = try await trial.open(.load)
            try await trial.wait { trial.window.loadContent != nil }
            trial.window.loadSession.take(.bar(100))
            #expect(trial.chosen != nil)
            window.miniaturize(nil)
            try await trial.wait(isFollowing: false, "minimised")
            #expect(trial.chosen != nil)
            trial.window.open()
            try await trial.wait(isFollowing: true, "out of the Dock")
            #expect(trial.chosen != nil)

            _ = try await trial.open(.disk)
            #expect(trial.window.loadContent == nil)
            _ = try await trial.open(.load)
            // What it said before is gone: it is there again with the first answer of the engine.
            try await trial.wait { trial.window.loadContent != nil }
            #expect(trial.chosen == nil)
            trial.window.loadSession.take(.bar(100))
            #expect(trial.chosen != nil)
            window.performClose(nil)
            #expect(trial.window.loadContent == nil)
        }

        @Test(.timeLimit(.minutes(1)))
        func aClickChangesTheSwitchesOfHogs() async throws {
            let trial = try Trial()
            defer { await trial.end() }
            let window = try await trial.open(.hogs)
            try await trial.wait { segments("List", in: window) != nil }

            // The right half of each switch, then the left half of the first. On GitHub's Mac each click also brings the
            // window to the front.
            try await trial.send(
                "a click on Services", until: { trial.window.hogsContent?.list == .services },
                by: {
                    let control = try #require(segments("List", in: window))
                    try click(control, across: 0.75)
                })
            try await trial.wait { segments("Period", in: window) == nil }
            try await trial.send(
                "a click on Processes", until: { trial.window.hogsContent?.list == .processes },
                by: {
                    let control = try #require(segments("List", in: window))
                    try click(control, across: 0.25)
                })
            try await trial.wait { segments("Period", in: window) != nil }
            try await trial.send(
                "a click on 7 days", until: { trial.window.hogsContent?.period == .week },
                by: {
                    let control = try #require(segments("Period", in: window))
                    try click(control, across: 0.75)
                })
        }

        /// Tab goes from the sidebar to the list switch, to the period switch and to the list, and Shift-Tab back. Where the
        /// keyboard is shows in what Left and Right change.
        @Test(.timeLimit(.minutes(1)))
        func tabReachesTheSwitchesOfHogsAndGoesBack() async throws {
            let trial = try Trial()
            defer { await trial.end() }
            let window = try await trial.open(.hogs)
            window.makeKey()
            try await trial.wait {
                segments("Period", in: window) != nil && window.firstResponder !== window
            }
            func tab(_ name: String, back: Bool = false) async throws {
                let before = window.firstResponder
                try await trial.send(
                    name, until: { window.firstResponder !== before },
                    by: {
                        try press(window, back ? "\u{19}" : "\t", code: 48, back ? .shift : [])
                    })
            }
            func arrow(_ name: String, right: Bool, until isDone: @MainActor () -> Bool)
                async throws
            {
                try await trial.send(
                    name, until: isDone,
                    by: {
                        try press(window, right ? "\u{F703}" : "\u{F702}", code: right ? 124 : 123)
                    })
            }

            try await tab("Tab from the views")
            try await tab("Tab from the settings")
            try await arrow("Right on the list switch", right: true) {
                trial.window.hogsContent?.list == .services
            }
            try await arrow("Left on the list switch", right: false) {
                trial.window.hogsContent?.list == .processes
            }
            try await trial.wait { segments("Period", in: window) != nil }
            try await tab("Tab from the list switch")
            try await arrow("Right on the period switch", right: true) {
                trial.window.hogsContent?.period == .week
            }
            try await tab("Tab from the period switch")

            try await tab("Shift-Tab from the list", back: true)
            try await arrow("Left on the period switch again", right: false) {
                trial.window.hogsContent?.period == .day
            }
            try await tab("Shift-Tab from the period switch", back: true)
            try await arrow("Right on the list switch again", right: true) {
                trial.window.hogsContent?.list == .services
            }
            try await tab("Shift-Tab from the list switch", back: true)
            try await tab("Shift-Tab from the settings", back: true)
            try await trial.send(
                "Down in the sidebar", until: { trial.memory.place.view != .hogs },
                by: { try press(window, "\u{F701}", code: 125) })
        }

        /// What is chosen stays when the view is left and when the window is closed. What the view said does not.
        @Test(.timeLimit(.minutes(1)))
        func whatIsChosenInHogsStays() async throws {
            let trial = try Trial()
            defer { await trial.end() }
            let window = try await trial.open(.hogs)
            try await trial.wait { trial.window.hogsContent != nil }
            #expect(trial.window.isFollowingHogs)
            trial.window.hogsSession.choose(HogsPeriod.week)
            trial.window.hogsSession.choose(HogsList.services)

            _ = try await trial.open(.disk)
            #expect(!trial.window.isFollowingHogs)
            #expect(trial.window.hogsContent == nil)
            _ = try await trial.open(.hogs)
            try await trial.wait { trial.window.hogsContent != nil }
            #expect(trial.window.hogsContent?.list == .services)
            #expect(trial.window.hogsContent?.period == .week)

            window.performClose(nil)
            #expect(!trial.window.isFollowingHogs)
            #expect(trial.window.hogsContent == nil)
            _ = try await trial.open()
            try await trial.wait { trial.window.hogsContent != nil }
            #expect(trial.window.hogsContent?.list == .services)
        }

        /// Plan 05, *Done when*: on a pretend battery no scan starts by itself, and a click on `Rescan` starts one, which
        /// the view follows to its end.
        @Test(.timeLimit(.minutes(1)))
        func aClickOnRescanStartsAScanOfThePretendMacAndTheViewFollowsIt() async throws {
            let folders = CountedFolders()
            let trial = try Trial(
                mac: .pretend(folders: folders, power: Power(isOnMains: false, charge: 70)))
            defer { await trial.end() }
            trial.read()
            let window = try await trial.open(.disk)
            window.setContentSize(NSSize(width: 760, height: 666))
            window.layoutIfNeeded()
            window.makeKey()
            try await trial.wait { trial.window.diskContent?.figure != nil }
            #expect(trial.window.diskContent?.header == "Not scanned yet")
            #expect(folders.downloadsAsked == 0)

            try await trial.send(
                "a click on Rescan", until: { trial.window.diskContent?.dependencies != nil },
                by: { try click(window, x: 700, y: 24) })
            #expect(trial.window.diskContent?.header.hasPrefix("Scanned today") == true)
            #expect(await trial.engine.diskState.last != nil)
        }

        /// What was made long and what is under the pointer go when the view is left or the window closes. The sort stays.
        @Test(.timeLimit(.minutes(1)))
        func theDiskViewIsFollowedOnlyWhileItIsSeenAndForgottenWhenItIsLeft() async throws {
            let trial = try Trial(mac: .pretend(folders: CountedFolders()))
            defer { await trial.end() }
            let window = try await trial.open(.disk)
            try await trial.wait { trial.window.diskContent != nil }
            #expect(trial.window.isFollowingDisk)
            trial.window.diskSession.take(.rescan)
            try await trial.wait { trial.window.diskContent?.dependencies != nil }
            trial.window.diskSession.take(.sort(.untouched))
            trial.window.diskSession.take(.showMore)
            #expect(trial.window.diskContent?.dependencies?.more == nil)

            func expectForgotten() async throws {
                try await trial.wait { trial.window.diskContent?.dependencies != nil }
                #expect(trial.window.diskContent?.dependencies?.more == "Show 1 more")
                #expect(trial.window.diskContent?.dependencies?.sort == .untouched)
                #expect(trial.window.pointed == nil)
            }
            _ = try await trial.open(.hogs)
            #expect(!trial.window.isFollowingDisk)
            #expect(trial.window.diskContent == nil)
            _ = try await trial.open(.disk)
            try await expectForgotten()

            trial.window.diskSession.take(.showMore)
            window.performClose(nil)
            #expect(!trial.window.isFollowingDisk)
            #expect(trial.window.diskContent == nil)
            _ = try await trial.open()
            try await expectForgotten()
        }

        @Test(.timeLimit(.minutes(1)))
        func theHealthViewIsFollowedOnlyWhileItIsSeenAndForgottenWhenItIsLeft() async throws {
            let trial = try Trial()
            defer { await trial.end() }
            let window = try await trial.open(.health)
            try await trial.wait { trial.window.healthContent != nil }
            #expect(trial.window.isFollowingHealth)

            _ = try await trial.open(.disk)
            #expect(!trial.window.isFollowingHealth)
            #expect(trial.window.healthContent == nil)
            _ = try await trial.open(.health)
            try await trial.wait { trial.window.healthContent != nil }

            window.performClose(nil)
            #expect(!trial.window.isFollowingHealth)
            #expect(trial.window.healthContent == nil)
            _ = try await trial.open()
            try await trial.wait { trial.window.healthContent != nil }
        }

        /// Plan 05, D14: also when the window is closed by then.
        @Test(.timeLimit(.minutes(1)))
        func afterOpenSystemSettingsTheRefusedPlacesAreReadOnceMore() async throws {
            let folders = CountedFolders()
            let trial = try Trial(mac: .pretend(folders: folders))
            defer { await trial.end() }
            let window = try await trial.open(.disk)
            trial.window.diskSession.take(.rescan)
            try await trial.wait { trial.window.diskContent?.dependencies != nil }
            #expect(folders.downloadsAsked == 1)

            trial.window.diskSession.take(.openSystemSettings)
            #expect(trial.actions.settingsOpened == 1)
            window.performClose(nil)
            trial.window.appBecameActive()
            try await trial.wait { folders.downloadsAsked == 2 }
        }

        /// The window with the list of services of a Mac on which one service fails: its row is the first, with the groups
        /// *Mine*, *Other software* and *Apple* under it.
        private func services(apples: Int = 1) async throws -> (Trial, MainWindow) {
            let trial = try Trial(mac: .withAFailingService(apples: apples))
            trial.read()
            let window = try await trial.open(.hogs)
            window.makeKey()
            trial.window.hogsSession.choose(HogsList.services)
            try await trial.wait { trial.window.hogsContent?.services != nil }
            return (trial, window)
        }

        /// The places from the top of the window: the header, the column headers, the row, and 16 points before each group.
        @Test(.timeLimit(.minutes(1)))
        func aClickOpensAServiceAndASecondFoldsIt() async throws {
            let (trial, window) = try await services()
            defer { await trial.end() }

            try await trial.send(
                "a click on the row", until: { trial.opened != nil },
                by: { try click(window, x: 320, y: 89) })
            try await trial.wait { trial.opened?.starts == "at login" }
            try await trial.send(
                "a second click on the row", until: { trial.opened == nil },
                by: { try click(window, x: 320, y: 89) })
        }

        /// The panel stands 6 points under the row, and its buttons at its foot.
        @Test(.timeLimit(.minutes(1)))
        func theTwoButtonsCopyThePathAndShowTheFile() async throws {
            let (trial, window) = try await services()
            defer { await trial.end() }
            trial.window.hogsSession.take(.press(.service(Mac.failing)))
            try await trial.wait { trial.opened?.starts == "at login" }

            try await trial.send(
                "a click on Copy path", until: { trial.actions.clipboard != nil },
                by: { try click(window, x: 370, y: 241) })
            #expect(trial.actions.clipboard == Mac.failingFile)
            #expect(trial.opened?.copyTitle == "Copied")
            #expect(trial.actions.shown.isEmpty)
            try await trial.send(
                "a click on Show in Finder", until: { !trial.actions.shown.isEmpty },
                by: { try click(window, x: 250, y: 241) })
            #expect(trial.actions.shown.first == Mac.failingFile)
        }

        @Test(.timeLimit(.minutes(1)))
        func aClickUnfoldsAppleAndShowMoreShowsTheRest() async throws {
            let (trial, window) = try await services(apples: 8)
            defer { await trial.end() }
            #expect(trial.apples == 0)

            try await trial.send(
                "a click on Apple", until: { trial.apples > 0 },
                by: { try click(window, x: 320, y: 226) })
            #expect(trial.apples == 5)
            try await trial.send(
                "a click on Show 3 more", until: { trial.apples == 8 },
                by: { try click(window, x: 215, y: 395) })
        }

        /// Plan 12, R3-9: of a long list of Apple's the runs are read for the rows on screen, and for those that are
        /// scrolled into sight then.
        @Test(.timeLimit(.minutes(1)))
        func theRunsOfApplesAreReadForTheRowsOnScreen() async throws {
            let (trial, window) = try await services(apples: 200)
            defer { await trial.end() }
            trial.window.hogsSession.take(.press(.group(.apple)))
            trial.window.hogsSession.take(.press(.more(.apple)))
            try await trial.wait { trial.apples == 200 && trial.runsOfApples.first == "4" }
            await trial.window.hogsSession.settled()
            #expect(trial.runsOfApples.last == "")
            #expect(trial.runsOfApples.count { !$0.isEmpty } < 100)

            func search(_ view: NSView) -> NSScrollView? {
                if let scroll = view as? NSScrollView { return scroll }
                return view.subviews.lazy.compactMap(search).first
            }
            let scroll = try #require(window.contentView.flatMap(search))
            // Again and again: a lazy stack knows its height better the further it has come. The rows at the foot are read
            // one after the other, which a slow Mac takes its time for.
            try await tryUntil(
                "a scroll to the foot of the list reads the last row", within: .seconds(30),
                until: { trial.runsOfApples.last == "4" },
                by: {
                    let height = scroll.documentView?.frame.height ?? 0
                    scroll.contentView.scroll(
                        to: NSPoint(x: 0, y: max(height - scroll.contentView.bounds.height, 0)))
                    scroll.reflectScrolledClipView(scroll.contentView)
                })
            await trial.window.hogsSession.settled()
            // Those between were scrolled past.
            #expect(trial.runsOfApples.count { !$0.isEmpty } < 200)
        }

        /// Tab goes from the sidebar to the list switch and into the list, where the keyboard begins at the first row.
        @Test(.timeLimit(.minutes(1)))
        func tabReachesTheServicesAndTheKeysOpenFoldAndUnfold() async throws {
            let (trial, window) = try await services()
            defer { await trial.end() }
            try await trial.wait {
                segments("List", in: window) != nil && window.firstResponder !== window
            }
            for name in ["Tab from the views", "Tab from the settings", "Tab from the list switch"]
            {
                let before = window.firstResponder
                try await trial.send(
                    name, until: { window.firstResponder !== before },
                    by: { try press(window, "\t", code: 48) })
            }

            try await trial.send(
                "Return on the first row", until: { trial.opened != nil },
                by: { try press(window, "\r", code: 36) })
            try await trial.send(
                "Escape", until: { trial.opened == nil },
                by: { try press(window, "\u{1B}", code: 53) })
            // Past *Mine* and *Other software* to *Apple*, and Return there.
            for _ in 0..<3 { try press(window, "\u{F701}", code: 125) }
            try await trial.send(
                "Return on Apple", until: { trial.apples > 0 },
                by: { try press(window, "\r", code: 36) })
            // Up to *Other software*, which folds.
            try press(window, "\u{F700}", code: 126)
            try await trial.send(
                "Space on Other software", until: { trial.isFolded(.otherSoftware) },
                by: { try press(window, " ", code: 49) })
        }

        @Test(.timeLimit(.minutes(1)))
        func whatWasUnfoldedIsFoldedAgainAfterTheViewWasLeftOrTheWindowClosed() async throws {
            let (trial, window) = try await services()
            defer { await trial.end() }
            func unfold() {
                trial.window.hogsSession.take(.press(.service(Mac.failing)))
                trial.window.hogsSession.take(.press(.group(.apple)))
                #expect(trial.opened != nil)
                #expect(trial.apples == 1)
            }
            func expectFolded() async throws {
                try await trial.wait { trial.window.hogsContent?.services != nil }
                #expect(trial.opened == nil)
                #expect(trial.apples == 0)
            }

            unfold()
            _ = try await trial.open(.disk)
            _ = try await trial.open(.hogs)
            try await expectFolded()

            unfold()
            window.performClose(nil)
            _ = try await trial.open()
            try await expectFolded()
        }

        /// The period switch goes with a click on `Services`: the keyboard goes along to the list switch, and Tab goes
        /// from there into the list.
        @Test(.timeLimit(.minutes(1)))
        func tabGoesIntoTheServicesAfterAClickOnTheirSwitch() async throws {
            let trial = try Trial(mac: .withAFailingService(apples: 1))
            defer { await trial.end() }
            trial.read()
            let window = try await trial.open(.hogs)
            window.makeKey()
            try await trial.wait {
                segments("Period", in: window) != nil && window.firstResponder !== window
            }
            func tab(_ name: String) async throws {
                let before = window.firstResponder
                try await trial.send(
                    name, until: { window.firstResponder !== before },
                    by: { try press(window, "\t", code: 48) })
            }
            for name in ["Tab from the views", "Tab from the settings", "Tab from the list switch"]
            {
                try await tab(name)
            }

            try await trial.send(
                "a click on Services", until: { trial.window.hogsContent?.list == .services },
                by: {
                    let control = try #require(segments("List", in: window))
                    try click(control, across: 0.75)
                })
            try await trial.wait {
                segments("Period", in: window) == nil && trial.window.hogsContent?.services != nil
            }
            try await tab("Tab after the click")
            try await trial.send(
                "Return in the list", until: { trial.opened != nil },
                by: { try press(window, "\r", code: 36) })
        }

        /// The chart has the keyboard, and the window is opened on another view, as by a row of the popover: the chart
        /// goes, and the arrows go from view to view again.
        @Test(.timeLimit(.minutes(1)))
        func openedOnAnotherViewTheSidebarHasTheKeyboard() async throws {
            let trial = try Trial()
            defer { await trial.end() }
            let window = try await trial.open(.load)
            window.makeKey()
            try await trial.wait { trial.window.loadContent != nil }
            try await trial.send(
                "a click on the chart", until: { trial.chosen != nil },
                by: { try click(window, x: 400, y: 180) })

            _ = try await trial.open(.disk)
            try await trial.send(
                "Down on the other view", until: { trial.memory.place.view != .disk },
                by: { try press(window, "\u{F701}", code: 125) })
        }

        /// The switch of this name, as it stands in the window.
        func segments(_ label: String, in window: NSWindow) -> SegmentsControl? {
            func search(_ view: NSView) -> SegmentsControl? {
                if let control = view as? SegmentsControl, control.accessibilityLabel() == label {
                    return control
                }
                for below in view.subviews {
                    if let control = search(below) { return control }
                }
                return nil
            }
            guard let content = window.contentView else { return nil }
            return search(content)
        }

        /// A click on a control, so far across it. It follows the pointer from the press to the release, which has to be
        /// waiting for it then: else the press never ends.
        func click(_ control: NSView, across share: Double, from: String = #function) throws {
            let window = try #require(control.window)
            let box = control.convert(control.bounds, to: nil)
            let point = CGPoint(x: box.minX + box.width * share, y: box.midY)
            func event(_ type: NSEvent.EventType) throws -> NSEvent {
                try #require(
                    NSEvent.mouseEvent(
                        with: type, location: point, modifierFlags: [],
                        timestamp: ProcessInfo.processInfo.systemUptime,
                        windowNumber: window.windowNumber, context: nil, eventNumber: 0,
                        clickCount: 1,
                        pressure: type == .leftMouseUp ? 0 : 1))
            }
            nonisolated(unsafe) let down = try event(.leftMouseDown)
            nonisolated(unsafe) let up = try event(.leftMouseUp)
            let name = "a click on \(control.accessibilityLabel() ?? "a control") in \(from)"
            inOwnLoop(for: 0.5, named: name) {
                NSApplication.shared.postEvent(up, atStart: false)
                window.sendEvent(down)
                // Where nothing waited for it, it is sent as any other.
                if let left = NSApplication.shared.nextEvent(
                    matching: .leftMouseUp, until: nil, inMode: .default, dequeue: true)
                {
                    window.sendEvent(left)
                }
            }
        }

        /// Does this in a loop of its own, and lets that run on until it is quiet. While AppKit waits for the release of a
        /// click it stops the loop of the main thread, and what it does late for a click or a key may do so too. So that
        /// of the tests is not the one that is stopped. No limit of a test can end this: one that took much longer than
        /// it was given says so in the log, and gives back that line.
        ///
        /// The time given is its upper bound. It ran it in full each time, also for a key that was handled at once, and
        /// that made the window tests slow (plan 13, R8-10, D16). It ends early when the work has been done, it has run
        /// its smallest time, and the loop has since lain a whole slice in which nothing woke it: no event, no timer, no
        /// block. So what AppKit does late, and what that asks for next, fall into this loop. A slice that something did
        /// wake is none of it, however long the loop waited before. An observer of the loop counts the wakes.
        @discardableResult
        func inOwnLoop(
            for seconds: Double, named name: String = #function,
            _ work: @escaping @MainActor () -> Void
        ) -> String? {
            let began = ContinuousClock.now
            let rest = Rest()
            // The last of the observers: what the others do before a wait is not part of it.
            let observer = CFRunLoopObserverCreateWithHandler(
                nil, CFRunLoopActivity([.beforeWaiting, .afterWaiting]).rawValue, true, CFIndex.max
            ) { _, activity in
                if activity == .beforeWaiting {
                    rest.since = ContinuousClock.now
                } else {
                    rest.woke = ContinuousClock.now
                    rest.wakes += 1
                }
            }
            CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .defaultMode)
            defer { CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .defaultMode) }
            RunLoop.main.perform(inModes: [.default]) {
                MainActor.assumeIsolated(work)
                rest.isWorkDone = true
            }
            let given = Duration.seconds(seconds)
            // Twice the quiet stretch, so that the wait of a slice is long enough also where it did not begin at once.
            let slice = pumpQuiet * 2
            var quiet = Duration.zero
            repeat {
                let start = ContinuousClock.now
                rest.wakes = 0
                let length = max(.zero, min(slice, began + given - start))
                let result = CFRunLoopRunInMode(.defaultMode, length / .seconds(1), true)
                quiet = quietOfSlice(
                    isTimedOut: result == .timedOut, wakes: rest.wakes, woke: rest.woke - start,
                    of: slice, waited: rest.woke - rest.since)
            } while !pumpIsOver(
                ran: ContinuousClock.now - began, of: given, isWorkDone: rest.isWorkDone,
                quiet: quiet)
            let took = ContinuousClock.now - began
            let said = slowPump(
                name, in: Test.current?.name ?? "none", took: took, given: given)
            if let said {
                print(said)
                fflush(stdout)
            }
            return said
        }

        /// A pump in which something held the main thread says so in the log, under its name (plan 13, D11). The work
        /// holds it well past the limit, so that a slow Mac changes nothing.
        @Test(.timeLimit(.minutes(1)))
        func aPumpThatTookTooLongIsSaidWithItsName() {
            keepTheTestsGoing()
            let said = inOwnLoop(for: 0.1, named: "a held loop") {
                Thread.sleep(forTimeInterval: 2)
            }
            #expect(said?.hasPrefix("The pump for a held loop in the test ") == true)
        }

        /// A click of the pointer here, counted from the top left of the window.
        func click(_ window: NSWindow, x: Double, y: Double) throws {
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                window.sendEvent(
                    try #require(
                        NSEvent.mouseEvent(
                            with: type, location: CGPoint(x: x, y: window.frame.height - y),
                            modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                            windowNumber: window.windowNumber, context: nil, eventNumber: 0,
                            clickCount: 1, pressure: type == .leftMouseUp ? 0 : 1)))
            }
        }

        func key(
            _ window: NSWindow, _ characters: String, code: UInt16,
            _ held: NSEvent.ModifierFlags = []
        ) throws -> NSEvent {
            try #require(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: held, timestamp: 0,
                    windowNumber: window.windowNumber, context: nil, characters: characters,
                    charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code))
        }

        func press(
            _ window: NSWindow, _ characters: String, code: UInt16,
            _ held: NSEvent.ModifierFlags = [], from: String = #function
        ) throws {
            nonisolated(unsafe) let event = try key(window, characters, code: code, held)
            let name = "\(keyName(code, shift: held.contains(.shift))) in \(from)"
            inOwnLoop(for: 0.3, named: name) { window.sendEvent(event) }
        }

        /// In the Dock nobody looks at it, and the keys do not go to it.
        @Test(.timeLimit(.minutes(1)))
        func minimisedItAsksForNothing() async throws {
            let trial = try Trial()
            defer { await trial.end() }
            let window = try await trial.open()
            try await trial.wait(isFollowing: true, "opened")
            #expect(trial.window.takesKeys)

            window.miniaturize(nil)
            try await trial.wait(isFollowing: false, "minimised")
            #expect(trial.window.isOpen)
            #expect(!trial.window.takesKeys)

            trial.window.open()
            try await trial.wait(isFollowing: true, "opened out of the Dock")
            #expect(!window.isMiniaturized)
        }

        /// Nor does anybody under another window. A test cannot put one there, so it tells the window what macOS says anew.
        /// On GitHub's Mac that is mostly that the window is not seen, but not in every run, and it can change meanwhile.
        @Test(.timeLimit(.minutes(1)))
        func itAsksForNothingWhileMacOSSaysThatNobodySeesIt() async throws {
            let trial = try Trial()
            defer { await trial.end() }
            let window = try await trial.open()
            try await trial.wait(isFollowing: true, "opened")

            trial.window.windowDidChangeOcclusionState(
                Notification(name: NSWindow.didChangeOcclusionStateNotification, object: window))
            try await trial.wait(
                isFollowing: window.occlusionState.contains(.visible), "told by macOS")
        }

        /// macOS may tell only after the next opening that the closed window is not seen, before there is something to show.
        @Test(.timeLimit(.minutes(1)))
        func toldLateThatItIsNotSeenItStillOpensAgain() async throws {
            let trial = try Trial()
            defer { await trial.end() }
            let window = try await trial.open()
            window.performClose(nil)

            trial.window.open()
            trial.window.windowDidChangeOcclusionState(
                Notification(name: NSWindow.didChangeOcclusionStateNotification, object: window))
            #expect(trial.window.isFollowing)
            try await trial.wait { trial.window.window?.isVisible == true }
        }

        /// A key is pressed until it does something: the sidebar has the keyboard soon after the window is there.
        @Test(.timeLimit(.minutes(1)))
        func theArrowsGoFromViewToView() async throws {
            let trial = try Trial()
            defer { await trial.end() }
            let window = try await trial.open(.load)
            window.makeKey()

            for (key, code, last) in [
                ("\u{F701}", UInt16(125), Topic.health), ("\u{F700}", 126, .load),
            ] {
                try await tryUntil(
                    "\(keyName(code)) to \(last) does nothing", every: .milliseconds(20),
                    until: { trial.memory.place.view == last },
                    by: {
                        let press = try #require(
                            NSEvent.keyEvent(
                                with: .keyDown, location: .zero,
                                modifierFlags: [.numericPad, .function],
                                timestamp: 0, windowNumber: window.windowNumber, context: nil,
                                characters: key, charactersIgnoringModifiers: key, isARepeat: false,
                                keyCode: code))
                        window.sendEvent(press)
                    })
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func aClickOnTheSidebarChoosesTheView() async throws {
            let trial = try Trial()
            defer { await trial.end() }
            let window = try await trial.open(.load)

            // Beside the name, where the item has nothing drawn.
            for (view, y) in [(Topic.disk, 126.0), (.hogs, 96)] {
                for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                    let click = try #require(
                        NSEvent.mouseEvent(
                            with: type, location: CGPoint(x: 110, y: window.frame.height - y),
                            modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                            windowNumber: window.windowNumber, context: nil, eventNumber: 0,
                            clickCount: 1, pressure: type == .leftMouseUp ? 0 : 1))
                    window.sendEvent(click)
                }
                try await trial.wait { trial.memory.place.view == view }
            }
        }

        /// It has no title bar to take hold of. The four places are the empty header, the name in it, the read time and the
        /// top of the sidebar. All but the third are below what macOS keeps for its own title bar.
        @Test(.timeLimit(.minutes(1)), arguments: [(400.0, 40.0), (190, 33), (700, 24), (120, 40)])
        func itsHeaderAndTheTopOfItsSidebarMoveIt(x: Double, y: Double) async throws {
            let content = WindowContent(PopoverScene.normal.overview)
            let window = DraggedWindow(WindowView(content, view: .load))
            defer { window.close() }
            window.orderFrontRegardless()
            window.layoutIfNeeded()

            // Neither the content nor the rest of the sidebar does.
            try await window.drag(x: 400, y: 300)
            try await window.drag(x: 60, y: 300)
            try await window.drag(x: x, y: y)
            try await wait(for: "the drag of the window") { window.drags > 0 }
            #expect(window.drags == 1)
        }
    }
}

extension OnScreen.LanternWindowTests {
    /// The window of the app keeps its smallest size when it is shown and laid out, at another view, and when it is opened
    /// again (plan 10, D14).
    @Test(.timeLimit(.minutes(1)))
    func theWindowOfTheAppKeepsItsSmallestSize() async throws {
        let trial = try Trial()
        defer { await trial.end() }
        func check(_ step: String, _ window: MainWindow) async throws {
            window.layoutIfNeeded()
            // SwiftUI takes the size away a turn later. A slower Mac can not turn this red.
            try await Task.sleep(for: .milliseconds(500))
            #expect(window.contentMinSize == CGSize(width: 680, height: 440), "\(step)")
            #expect(window.minSize == CGSize(width: 680, height: 440), "\(step)")
        }

        let window = try await trial.open(.load)
        try await trial.wait { trial.window.loadContent != nil }
        try await check("opened", window)
        _ = try await trial.open(.disk)
        try await trial.wait { trial.window.diskContent != nil }
        try await check("another view", window)
        window.performClose(nil)
        try await check("opened again", try await trial.open())
    }

    /// Asked as a drag asks, through its delegate, the window answers with no less than its smallest content.
    @Test(.timeLimit(.minutes(1)))
    func aResizeBelowTheSmallestSizeIsAnsweredWithTheSmallestSize() async throws {
        let trial = try Trial()
        defer { await trial.end() }
        let window = try await trial.open()
        /// The size of the content of the frame that is answered, when one for a content of this size is asked for.
        func answer(_ width: Double, _ height: Double) throws -> CGSize {
            let content = CGRect(x: 0, y: 0, width: width, height: height)
            let asked = window.frameRect(forContentRect: content).size
            let answered = try #require(window.delegate?.windowWillResize?(window, to: asked))
            return window.contentRect(forFrameRect: CGRect(origin: .zero, size: answered)).size
        }

        #expect(try answer(300, 200) == CGSize(width: 680, height: 440))
        #expect(try answer(900, 600) == CGSize(width: 900, height: 600))
        // Only the side that is too small is changed.
        #expect(try answer(300, 600) == CGSize(width: 680, height: 600))
        #expect(try answer(900, 200) == CGSize(width: 900, height: 440))
    }
}
