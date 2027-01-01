import AppKit
import LanternPretend
import SwiftUI
import Testing

@testable import LanternKit
@testable import LanternLook

/// The window of the app on the Disk view, with what a pretend scene says in it. It keeps what the user did.
@MainActor
private final class DiskTrial {
    private final class Done {
        var steps: [DiskStep] = []
        var settings = 0
    }

    private let done = Done()
    let model: WindowModel
    let window: MainWindow

    /// `then` does with each step what the app would do with it.
    init(
        _ scene: DiskScene, width: Double = 760, height: Double,
        then: @escaping @MainActor (DiskStep) -> Void = { _ in }
    ) {
        keepTheTestsGoing()
        NSApplication.shared.setActivationPolicy(.accessory)
        model = WindowModel(
            WindowContent(scene.overview, clock: PopoverScene.clock), view: .disk,
            steps: WindowSteps(
                openSettings: { [done] in done.settings += 1 },
                takeDisk: { [done] in
                    done.steps.append($0)
                    then($0)
                }))
        model.disk = scene.content
        window = MainWindow(WindowView(model))
        window.setContentSize(NSSize(width: width, height: height))
        NSApplication.shared.activate()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        window.layoutIfNeeded()
    }

    var steps: [DiskStep] { done.steps }
    var settings: Int { done.settings }
    func forget() { done.steps = [] }

    /// What the window has, for a wait that ran out.
    var state: String {
        """
        Done: \(steps), visible: \(window.isVisible), key: \(window.isKeyWindow), app active: \
        \(NSApplication.shared.isActive), keyboard: \(String(describing: window.firstResponder))
        """
    }

    /// Does this again and again until it has had its effect. Where it has none in its time, the test ends here.
    func send(
        _ name: String, within limit: Duration = .seconds(8), until isDone: @MainActor () -> Bool,
        by act: @MainActor () throws -> Void
    ) async throws {
        try await tryUntil(name, within: limit, state: { state }, until: { isDone() }, by: act)
    }
}

private let toolCaches = "\(Mac.pretendHome)/.cache"
private let appCaches = "\(Mac.pretendHome)/Library/Caches"
private let ollama = "\(Mac.pretendHome)/.ollama/models"

/// From the top of the window: the heights from the column headers of the known places to their last row, and those
/// below them with the row of one project.
private let placeHeights = 240.0..<446.0
private let projectHeights = 446.0..<660.0

extension OnScreen.LanternWindowTests {
    /// Waits until the sidebar has the keyboard, which it has soon after the window is there.
    private func ready(_ trial: DiskTrial) async throws {
        try await Task.sleep(for: .milliseconds(100))
        try await tryUntil(
            "the sidebar getting the keyboard", within: .seconds(5), every: .milliseconds(10),
            state: { trial.state }, until: { trial.window.firstResponder !== trial.window })
    }

    private func tab(
        _ trial: DiskTrial, _ name: String, back: Bool = false, within limit: Duration = .seconds(8)
    ) async throws {
        let window = trial.window
        let before = window.firstResponder
        try await trial.send(
            name, within: limit, until: { window.firstResponder !== before },
            by: { try press(window, back ? "\u{19}" : "\t", code: 48, back ? .shift : []) })
    }

    /// The places from the top of the window: the header with `Rescan`, the rows of the known places from 250 on, each
    /// 28 high, the heading of the projects, and under their three rows `Show 16 more`.
    @Test(.timeLimit(.minutes(1)))
    func aClickOnEachButtonOfDiskSaysWhatIsWanted() async throws {
        let trial = DiskTrial(.scanned, height: 666)
        defer { trial.window.close() }
        let window = trial.window
        func expect(_ step: DiskStep, x: Double, y: Double) async throws {
            try await trial.send(
                "a click for \(step)", until: { trial.steps.contains(step) },
                by: { try click(window, x: x, y: y) })
        }

        try await expect(.rescan, x: 700, y: 24)
        // The pointer is over the row of the Ollama models, which shows its two symbols.
        trial.model.pointed = .ollamaModels
        try await Task.sleep(for: .milliseconds(100))
        try await expect(.showInFinder(ollama), x: 699, y: 348)
        try await expect(.copyPath(ollama), x: 726, y: 348)
        try await expect(.showMore, x: 215, y: 619)
        try await trial.send(
            "a click on Untouched", until: { trial.steps.contains(.sort(.untouched)) },
            by: {
                let control = try #require(segments("Sort by", in: window))
                try click(control, across: 0.75)
            })
    }

    /// Plan 14, D2: by its symbol and by the action of VoiceOver on the row, and nothing for `Show in Finder`.
    @Test(.timeLimit(.minutes(2)))
    func aPathCopiedByItsSymbolOrByItsActionIsAnnounced() async throws {
        let announcer = PretendAnnouncer()
        let session = DiskSession(
            AppEngine { throw RecordError.inUse }, actions: PretendFileActions(),
            announce: { announcer.announce($0) }, show: { _ in })
        let trial = DiskTrial(.scanned, height: 666, then: { session.take($0) })
        defer { trial.window.close() }
        let window = trial.window

        // The pointer is over the row of the Ollama models, which shows its two symbols.
        trial.model.pointed = .ollamaModels
        try await Task.sleep(for: .milliseconds(100))
        try await trial.send(
            "a click on Show in Finder", until: { trial.steps.contains(.showInFinder(ollama)) },
            by: { try click(window, x: 699, y: 348) })
        #expect(announcer.said == [])

        trial.forget()
        try await trial.send(
            "a click on Copy path", until: { trial.steps.contains(.copyPath(ollama)) },
            by: { try click(window, x: 726, y: 348) })
        // Once for each time that the path was put on the clipboard.
        #expect(announcer.said == trial.steps.map { _ in "Path copied" })

        let row = try #require(
            DiskScene.scanned.content.places.first { $0.place == .ollamaModels })
        let reading = await Spoken.read(window) { !$0.named(row.spoken).isEmpty }
        nonisolated(unsafe) let element = try #require(
            reading.named(row.spoken).first, "\(reading.list)")
        trial.forget()
        let before = announcer.said
        inOwnLoop(for: 0.3, named: "the action Copy path") {
            _ = element.perform(DiskContent.copyPathTitle)
        }
        try await wait(for: "the action to copy") { trial.steps == [.copyPath(ollama)] }

        #expect(announcer.said == before + ["Path copied"], "\(reading.list)")
    }

    /// The row that is not allowed is the last, and higher than the others.
    @Test(.timeLimit(.minutes(1)))
    func aClickOpensSystemSettingsAndSettingsFromDisk() async throws {
        let refused = DiskTrial(.notAllowed, height: 690)
        defer { refused.window.close() }
        try await refused.send(
            "a click on Open System Settings",
            until: { refused.steps.contains(.openSystemSettings) },
            by: { try click(refused.window, x: 665, y: 434) })

        let empty = DiskTrial(.noCodeFolders, height: 640)
        defer { empty.window.close() }
        try await empty.send(
            "a click on Settings", until: { empty.settings > 0 },
            by: { try click(empty.window, x: 356, y: 556) })
        #expect(empty.steps.isEmpty)
    }

    @Test(.timeLimit(.minutes(1)))
    func whileAScanRunsRescanDoesNothing() async throws {
        let trial = DiskTrial(.scanning, height: 706)
        defer { trial.window.close() }
        /// A click on the part of `Sort by` this far across, until it says so.
        func sort(_ sort: DiskSort, across: Double) async throws {
            try await trial.send(
                "a click on \(sort.name)", until: { trial.steps.contains(.sort(sort)) },
                by: {
                    let control = try #require(segments("Sort by", in: trial.window))
                    try click(control, across: across)
                })
        }
        // A click that does something shows that the clicks arrive: the first ones on a new window can be lost.
        try await sort(.size, across: 0.25)
        try click(trial.window, x: 700, y: 24)
        // They are taken in their order: once this one has had its effect, that on `Rescan` has had any that it has.
        try await sort(.untouched, across: 0.75)
        #expect(!trial.steps.contains(.rescan))
    }

    /// Tab goes from the sidebar to `Rescan`, to the known places, to the switch and to the projects, and Shift-Tab back.
    @Test(.timeLimit(.minutes(1)))
    func theKeyboardGoesThroughDisk() async throws {
        let trial = DiskTrial(.scanned, height: 666)
        defer { trial.window.close() }
        let window = trial.window
        try await ready(trial)
        func tab(_ name: String, back: Bool = false) async throws {
            try await self.tab(trial, name, back: back)
        }
        func expect(_ step: DiskStep, _ characters: String, code: UInt16) async throws {
            trial.forget()
            try await trial.send(
                "\(keyName(code)) for \(step)", until: { trial.steps.contains(step) },
                by: { try press(window, characters, code: code) })
        }
        func arrow(_ characters: String, code: UInt16) throws {
            try press(window, characters, code: code)
        }
        let (up, down, left, right) = ("\u{F700}", "\u{F701}", "\u{F702}", "\u{F703}")

        try await tab("Tab from the views")
        try await tab("Tab from the settings")
        try await expect(.rescan, " ", code: 49)
        try await tab("Tab from Rescan")
        try await expect(.showInFinder(toolCaches), "\r", code: 36)
        try arrow(right, code: 124)
        try await expect(.copyPath(toolCaches), " ", code: 49)
        try arrow(down, code: 125)
        try await expect(.copyPath(appCaches), "\r", code: 36)
        try arrow(left, code: 123)
        try arrow(up, code: 126)
        try await expect(.showInFinder(toolCaches), "\r", code: 36)

        try await tab("Tab from the places")
        try await expect(.sort(.untouched), right, code: 124)
        try await tab("Tab from the switch")
        for _ in 0..<3 { try arrow(down, code: 125) }
        try await expect(.showMore, "\r", code: 36)

        try await tab("Shift-Tab from the projects", back: true)
        try await expect(.sort(.untouched), right, code: 124)
        try await tab("Shift-Tab from the switch", back: true)
        try await expect(.showInFinder(toolCaches), "\r", code: 36)
        try await tab("Shift-Tab from the places", back: true)
        try await expect(.rescan, "\r", code: 36)
    }

    /// The button stays a stop while a scan runs: a press does nothing then, and the keyboard is still there after it.
    ///
    /// The limits of its waits add up to 38.4 seconds of its 60: the sidebar 5.1; six keys that are waited for, three
    /// of them Tab, 5 each, and each with one pump and pause of 0.35 beyond that; three scenes of 0.2; and two keys that
    /// are pressed once, 0.3 each.
    @Test(.timeLimit(.minutes(1)))
    func theKeyboardStaysOnRescanWhileAScanRuns() async throws {
        let trial = DiskTrial(.scanned, height: 666)
        defer { trial.window.close() }
        let window = trial.window
        try await ready(trial)
        let limit = Duration.seconds(5)
        func expect(_ step: DiskStep, _ characters: String, code: UInt16) async throws {
            trial.forget()
            try await trial.send(
                "\(keyName(code)) for \(step)", within: limit,
                until: { trial.steps.contains(step) },
                by: { try press(window, characters, code: code) })
        }
        func show(_ scene: DiskScene) async throws {
            trial.model.disk = scene.content
            try await Task.sleep(for: .milliseconds(200))
        }
        try await tab(trial, "Tab from the views", within: limit)
        try await tab(trial, "Tab from the settings", within: limit)
        try await expect(.rescan, " ", code: 49)

        try await show(.scanning)
        trial.forget()
        try press(window, " ", code: 49)
        try press(window, "\r", code: 36)
        #expect(trial.steps.isEmpty)
        try await show(.scanned)
        try await expect(.rescan, "\r", code: 36)

        // From there Tab goes on, also while the scan runs.
        try await show(.scanning)
        try await tab(trial, "Tab from Rescan in a scan", within: limit)
        try await expect(.showInFinder(toolCaches), "\r", code: 36)
    }

    /// The scanned scene with so many of its projects, as a scan finds them.
    private func scanned(projects: Int) -> DiskContent {
        var state = DiskScene.scanned.state
        let all = state.last?.projects ?? []
        state.last?.projects = Array(all.prefix(projects))
        return DiskContent(
            state, now: DiskScene.now, home: Mac.pretendHome, clock: PopoverScene.clock)
    }

    /// Tab to the switch of the sort, and Right there shows that the keyboard has arrived.
    private func toTheSwitch(_ trial: DiskTrial) async throws {
        try await ready(trial)
        for name in [
            "Tab from the views", "Tab from the settings", "Tab from Rescan", "Tab from the places",
        ] {
            try await tab(trial, name)
        }
        try await trial.send(
            "Right at the switch", until: { trial.steps.contains(.sort(.untouched)) },
            by: { try press(trial.window, "\u{F703}", code: 124) })
        trial.forget()
    }

    /// From the top of the window: the first line across half of it that is drawn in the accent, between these heights.
    /// It is the upper side of the ring round a row.
    private func ringTop(
        _ window: NSWindow, in heights: Range<Double> = placeHeights
    ) throws -> Double? {
        let content = try #require(window.contentView)
        content.layoutSubtreeIfNeeded()
        let picture = try #require(content.bitmapImageRepForCachingDisplay(in: content.bounds))
        content.cacheDisplay(in: content.bounds, to: picture)
        let scale = Double(picture.pixelsWide) / content.bounds.width
        let value = ColourToken.accent.value(in: .aqua)
        let accent = [16, 8, 0].map { Double((value >> $0) & 0xFF) / 255 }
        func isAccent(_ x: Int, _ y: Int) -> Bool {
            guard let colour = picture.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else {
                return false
            }
            let parts = [colour.redComponent, colour.greenComponent, colour.blueComponent]
            return zip(parts, accent).allSatisfy { abs(Double($0) - $1) < 0.12 }
        }
        let across = Int(Dimension.sidebarWidth.points * scale)..<picture.pixelsWide
        let lines = Int(heights.lowerBound * scale)..<Int(heights.upperBound * scale)
        let row = lines.first { y in
            across.count(where: { isAccent($0, y) }) > across.count / 2
        }
        return row.map { Double($0) / scale }
    }

    /// Plan 14, R10-9: the keyboard is in the projects, or at the switch of the sort, and a scan finds no dependency
    /// folder any more. It goes to the first of the known places, with its ring, and Down goes to the second.
    @Test(.timeLimit(.minutes(2)), arguments: [DiskPart.projects, .sortBy])
    func theKeyboardGoesToThePlacesWhenWhatItIsAtGoes(_ part: DiskPart) async throws {
        let trial = DiskTrial(.scanned, height: 666)
        defer { trial.window.close() }
        let window = trial.window
        window.appearance = NSAppearance(named: .aqua)
        trial.model.disk = scanned(projects: 1)
        try await toTheSwitch(trial)
        if part == .projects {
            try await tab(trial, "Tab from the switch")
            // A Tab of the user shows the ring. That of a test goes to the window past the app, which has no event of it
            // then, so the ring comes with Up, which stays at the first project.
            try await trial.send(
                "Up at the first project",
                until: { (try? ringTop(window, in: projectHeights)) != nil },
                by: { try press(window, "\u{F700}", code: 126) })
        }
        #expect(try ringTop(window) == nil)

        trial.model.disk = scanned(projects: 0)
        try await wait(for: "the switch to go") { segments("Sort by", in: window) == nil }
        try await wait(for: "the ring round a place") { try ringTop(window) != nil }
        let first = try #require(try ringTop(window))
        try await trial.send(
            "Return at the first place",
            until: { trial.steps.contains(.showInFinder(toolCaches)) },
            by: { try press(window, "\r", code: 36) })
        trial.forget()
        try press(window, "\u{F701}", code: 125)
        try await trial.send(
            "Return at the second place",
            until: { trial.steps.contains(.showInFinder(appCaches)) },
            by: { try press(window, "\r", code: 36) })
        try await wait(for: "the ring a row lower") {
            guard let top = try ringTop(window) else { return false }
            return abs(top - first - Dimension.rowHeight.points) < 3
        }
    }

    /// The keyboard was in the projects and is back at `Rescan` when they go: it is not taken from there.
    @Test(.timeLimit(.minutes(2)))
    func theKeyboardStaysAtRescanWhenTheProjectsGo() async throws {
        let trial = DiskTrial(.scanned, height: 666)
        defer { trial.window.close() }
        let window = trial.window
        trial.model.disk = scanned(projects: 1)
        try await toTheSwitch(trial)
        try await tab(trial, "Tab from the switch")
        for name in ["the projects", "the switch", "the places"] {
            try await tab(trial, "Shift-Tab from \(name)", back: true)
        }

        trial.model.disk = scanned(projects: 0)
        try await wait(for: "the switch to go") { segments("Sort by", in: window) == nil }
        trial.forget()
        try await trial.send(
            "Space at Rescan", until: { !trial.steps.isEmpty },
            by: { try press(window, " ", code: 49) })

        #expect(trial.steps.allSatisfy { $0 == .rescan }, "\(trial.steps)")
    }

    /// In the smallest window the switch of the sort is below the edge. Its place in the window says where the view is
    /// scrolled to.
    @Test(.timeLimit(.minutes(1)))
    func inTheSmallestWindowTheKeyboardScrollsDisk() async throws {
        let trial = DiskTrial(.scanned, width: 680, height: 440)
        defer { trial.window.close() }
        let window = trial.window
        try await ready(trial)
        let control = try #require(segments("Sort by", in: window))
        /// From the top of the window.
        func top() -> Double {
            window.frame.height - control.convert(control.bounds, to: nil).maxY
        }
        func isSeen() -> Bool { top() >= 0 && top() + control.bounds.height <= 440 }
        let start = top()
        #expect(!isSeen())
        func send(
            _ name: String, _ characters: String, code: UInt16, until isDone: @MainActor () -> Bool
        ) async throws {
            try await trial.send(
                name, until: isDone, by: { try press(window, characters, code: code) })
        }
        func isAtTheTop() -> Bool { abs(top() - start) < 1 }

        try await tab(trial, "Tab from the views")
        try await tab(trial, "Tab from the settings")
        try await tab(trial, "Tab from Rescan")
        try await send("Page Down", "\u{F72D}", code: 121) { top() < start - 1 }
        try await send("Page Up", "\u{F72C}", code: 116) { isAtTheTop() }
        // The keyboard is still at the first place.
        try await send("Page Down again", "\u{F72D}", code: 121) { top() < start - 1 }
        try await send("Up at the first place", "\u{F700}", code: 126) { isAtTheTop() }
        try await send("Page Down after that", "\u{F72D}", code: 121) { top() < start - 1 }
        try await send("Up once more", "\u{F700}", code: 126) { isAtTheTop() }

        try await tab(trial, "Tab from the places")
        try await trial.send("the switch coming into sight", until: isSeen, by: {})
        // On to the projects, whose first row is below the edge: Tab brings it into sight, and the view moves on.
        let before = top()
        try await tab(trial, "Tab from the switch")
        try await trial.send(
            "the first project coming into sight", until: { top() < before - 1 }, by: {})
        // Back to the top, and Shift-Tab to the switch, which is below the edge again.
        try await send("Page Up in the projects", "\u{F72C}", code: 116) { isAtTheTop() }
        try await tab(trial, "Shift-Tab to the switch", back: true)
        try await trial.send("the switch coming back into sight", until: isSeen, by: {})
    }

    /// The window is so high that it cuts the switch of the sort in its middle. The half that is seen is clicked: the
    /// switch takes the keyboard, and the view stays where it is. A click in a list takes no keyboard, so no test
    /// can have one scroll.
    @Test(.timeLimit(.minutes(1)))
    func aClickOnTheSwitchSeenInPartDoesNotScrollDisk() async throws {
        let trial = DiskTrial(.scanned, width: 680, height: 440)
        defer { trial.window.close() }
        let window = trial.window
        try await ready(trial)
        let control = try #require(segments("Sort by", in: window))
        /// From the top of the window.
        func top() -> Double {
            window.frame.height - control.convert(control.bounds, to: nil).maxY
        }
        let start = top()
        window.setContentSize(NSSize(width: 680, height: start + control.bounds.height / 2 + 4))
        window.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(200))
        #expect(abs(top() - start) < 1)

        try await trial.send(
            "a click on what is seen of the switch", until: { !trial.steps.isEmpty },
            by: { try click(control, across: 0.75) })
        try await Task.sleep(for: .milliseconds(500))

        #expect(abs(top() - start) < 1)
    }

    /// A cell of the lists that is wider than its column keeps its words whole and ends where the column ends.
    @Test(.timeLimit(.minutes(1)))
    func wordsWiderThanTheirColumnStayWholeAndReachOutToTheLeft() async throws {
        keepTheTestsGoing()
        final class Boxes {
            var free = CGRect.zero
            var inColumn = CGRect.zero
        }
        let boxes = Boxes()
        let words = Text("not allowed").font(.token(.row))
        // The second column is from 160 to 180.
        let view = VStack(alignment: .leading, spacing: 0) {
            words.fixedSize().onGeometryChange(for: CGRect.self) {
                $0.frame(in: .named("row"))
            } action: {
                boxes.free = $0
            }
            ShareColumns(shares: [0.8, 0.1, 0.1]) {
                Color.clear
                words.onGeometryChange(for: CGRect.self) {
                    $0.frame(in: .named("row"))
                } action: {
                    boxes.inColumn = $0
                }
                .wholeCell()
                Color.clear
            }
            .frame(height: 28)
        }
        .frame(width: 200, alignment: .leading)
        .coordinateSpace(.named("row"))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 60), styleMask: .borderless,
            backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentView = NSHostingView(rootView: view)
        window.orderFrontRegardless()
        window.layoutIfNeeded()
        try await tryUntil(
            "the two cells laid out", within: .seconds(5), every: .milliseconds(10),
            state: { "Free \(boxes.free), in its column \(boxes.inColumn)" },
            until: { boxes.inColumn.width != 0 && boxes.free.width != 0 })
        #expect(boxes.free.width > 20)
        #expect(abs(boxes.inColumn.width - boxes.free.width) < 1)
        #expect(abs(boxes.inColumn.maxX - 180) < 1)
    }
}
