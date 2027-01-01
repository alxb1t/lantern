import AppKit
import LanternPretend
import Testing

@testable import LanternKit
@testable import LanternLook

// The keys that scroll, in Services and in Load (plan 14, D7).

private let height = 440.0

/// The window of the app with a content of a test's own in it. It keeps what the user did.
@MainActor
private final class KeyTrial {
    private final class Done {
        var pressed: [ServiceStop] = []
        var steps: [LoadStep] = []
    }

    private let done = Done()
    let window: MainWindow

    init(_ view: Topic, fill: @MainActor (WindowModel) -> Void) {
        keepTheTestsGoing()
        NSApplication.shared.setActivationPolicy(.accessory)
        let model = WindowModel(
            WindowContent(PopoverScene.normal.overview, clock: PopoverScene.clock), view: view,
            steps: WindowSteps(
                takeStep: { [done] in done.steps.append($0) },
                takeService: { [done] in
                    if case .press(let stop) = $0 { done.pressed.append(stop) }
                }))
        fill(model)
        window = MainWindow(WindowView(model))
        window.setContentSize(NSSize(width: 760, height: height))
        NSApplication.shared.activate()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        window.layoutIfNeeded()
    }

    var pressed: [ServiceStop] { done.pressed }
    var steps: [LoadStep] { done.steps }
    func forget() {
        done.pressed = []
        done.steps = []
    }

    /// The scroll view of the window: that of the view, for the sidebar has none.
    func scrollView() async throws -> NSScrollView {
        func search(_ view: NSView) -> NSScrollView? {
            if let scroll = view as? NSScrollView { return scroll }
            return view.subviews.lazy.compactMap(search).first
        }
        try await wait(for: "the scroll view") { window.contentView.flatMap(search) != nil }
        return try #require(window.contentView.flatMap(search))
    }

    /// Does this again and again until it has had its effect.
    func send(
        _ name: String, until isDone: @MainActor () -> Bool, by act: @MainActor () throws -> Void
    ) async throws {
        try await tryUntil(name, state: { state }, until: { isDone() }, by: act)
    }

    /// What the window has, for a wait that ran out.
    private var state: String {
        """
        Pressed: \(pressed), steps: \(steps), keyboard: \
        \(String(describing: window.firstResponder))
        """
    }
}

/// The list of the services with more of one's own than the window shows, all of them listed.
private func manyServices() -> HogsContent {
    let now = HealthScene.date
    var listing = ServiceListing(
        services: (100..<160).map {
            KnownService(
                id: ServiceID(label: "com.acme.loom\($0)", domain: .user(Mac.pretendUser)),
                state: .running, since: now, lastExit: .code(0), owner: .mine)
        }, now: now, home: Mac.pretendHome)
    listing.long = [.mine]
    return HogsScene.content(of: listing)
}

private func loom(_ number: Int) -> ServiceStop {
    .service(ServiceID(label: "com.acme.loom\(number)", domain: .user(Mac.pretendUser)))
}

/// The first peak of the scene chosen, so that `Next peak` can be pressed, with more under it than the window shows.
private func firstPeak() throws -> LoadContent {
    let day = LoadScene.peakSelected.day
    let last = try #require(day.choice(after: .bar(121), from: nil))
    let first = try #require(day.choice(after: .previousPeak, from: last))
    let processes = (10..<22).map {
        ProcessUse(
            name: "loom-\($0)", app: "Loom", cpuTime: .seconds(50), over: .seconds(100),
            residentBytes: 1_000_000)
    }
    return LoadContent(
        day, nil, clock: PopoverScene.clock, choice: first,
        answer: LoadAnswer(choice: first, processes: processes), seen: day.load(of: first))
}

extension OnScreen.LanternWindowTests {
    /// Tab past these stops, the first of which has the keyboard soon after the window is there.
    private func tab(_ trial: KeyTrial, past stops: [String]) async throws {
        let window = trial.window
        try await wait(for: "the sidebar with the keyboard") { window.firstResponder !== window }
        for stop in stops {
            let before = window.firstResponder
            try await trial.send(
                "Tab from \(stop)", until: { window.firstResponder !== before },
                by: { try press(window, "\t", code: 48) })
        }
    }

    /// Page Down and Page Up scroll by what is seen and leave the row that has the keyboard; the next arrow brings
    /// its row back into sight.
    @Test(.timeLimit(.minutes(2)))
    func thePageKeysScrollServicesAndLeaveTheRow() async throws {
        let trial = KeyTrial(.hogs) { $0.hogs = manyServices() }
        defer { trial.window.close() }
        let window = trial.window
        let scroll = try await trial.scrollView()
        try await tab(trial, past: ["the views", "the settings", "the list switch"])
        func offset() -> Double { scroll.contentView.bounds.minY }
        func seen() -> Double { scroll.contentView.bounds.height }
        func key(_ characters: String, _ code: UInt16) throws {
            try press(window, characters, code: code)
        }
        /// Return presses the row with the keyboard, and says which that is.
        func row() async throws -> ServiceStop? {
            trial.forget()
            try await trial.send(
                "Return", until: { !trial.pressed.isEmpty }, by: { try key("\r", 36) })
            return trial.pressed.first
        }
        // The keyboard is at the title of the group, and Down takes it to the first service.
        #expect(try await row() == ServiceStop.group(.mine))
        try key("\u{F701}", 125)
        #expect(try await row() == loom(100))
        let start = offset()

        try key("\u{F72D}", 121)
        try await wait(for: "Page Down to scroll by what is seen") {
            offset() - start > 0.8 * seen()
        }
        #expect(offset() - start < 1.2 * seen())
        try key("\u{F72C}", 116)
        try await wait(for: "Page Up to scroll back") { abs(offset() - start) < 2 }
        #expect(try await row() == loom(100))

        // Two pages down the row is far from what is seen.
        try key("\u{F72D}", 121)
        try await wait(for: "the first page") { offset() - start > 0.8 * seen() }
        try key("\u{F72D}", 121)
        try await wait(for: "the second page") { offset() - start > 1.6 * seen() }
        try key("\u{F701}", 125)
        try await wait(for: "the row of the keyboard to come into sight") {
            offset() - start < 0.5 * seen()
        }
        #expect(try await row() == loom(101))
    }

    /// With the keyboard on a button of the choice the keys that scroll do so, and the button is still pressed.
    @Test(.timeLimit(.minutes(2)))
    func theScrollKeysScrollLoadWithTheKeyboardOnNextPeak() async throws {
        let content = try firstPeak()
        #expect(content.selection?.hasPrevious == false)
        #expect(content.selection?.hasNext == true)
        let trial = KeyTrial(.load) { $0.load = content }
        defer { trial.window.close() }
        let window = trial.window
        let scroll = try await trial.scrollView()
        // `Previous peak` cannot be used, so Tab goes from the chart to `Next peak`.
        try await tab(trial, past: ["the views", "the settings", "the chart"])
        func offset() -> Double { scroll.contentView.bounds.minY }
        func key(_ characters: String, _ code: UInt16) throws {
            try press(window, characters, code: code)
        }
        func space() async throws {
            trial.forget()
            try await trial.send(
                "Space on Next peak", until: { !trial.steps.isEmpty }, by: { try key(" ", 49) })
            #expect(trial.steps.allSatisfy { $0 == .nextPeak }, "\(trial.steps)")
        }
        try await space()
        let start = offset()

        try key("\u{F701}", 125)
        try await wait(for: "Down to scroll") { offset() - start > 20 }
        try key("\u{F700}", 126)
        try await wait(for: "Up to scroll back") { abs(offset() - start) < 2 }
        try key("\u{F72D}", 121)
        try await wait(for: "Page Down to scroll") {
            offset() - start > 1.5 * 3 * Dimension.rowHeight.points
        }
        try key("\u{F72C}", 116)
        try await wait(for: "Page Up to scroll back") { abs(offset() - start) < 2 }
        try await space()
    }
}
