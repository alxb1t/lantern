import AppKit
import LanternPretend
import Testing

@testable import LanternKit
@testable import LanternLook

/// A window of the app with a folder of its own, on a pretend Mac.
@MainActor
private final class Trial {
    let folder: URL
    let engine: Engine
    let window: LanternWindow
    let memory: WindowMemory
    private let words = Words()
    @MainActor private final class Words { var all: [String] = [] }

    /// As after a new start it can go on with the place that another has kept.
    init(after other: Trial? = nil) throws {
        NSApplication.shared.setActivationPolicy(.accessory)
        folder = FileManager.default.temporaryDirectory.appending(
            path: "lantern-test-\(UUID().uuidString)")
        let engine = try Engine(mac: .pretend(), folder: folder)
        self.engine = engine
        memory = WindowMemory(folder: other?.folder ?? folder)
        window = LanternWindow(
            engine: AppEngine { engine }, memory: memory, say: { [words] in words.all.append($0) })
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

    func wait(until isSo: @MainActor () async -> Bool) async throws {
        while await !isSo() { try await Task.sleep(for: .milliseconds(10)) }
    }

    /// Waits until the engine reads as often as for a screen, or no longer.
    func wait(isFollowing: Bool, _ after: String) async throws {
        let end = ContinuousClock.now + .seconds(20)
        while await engine.openScreens != (isFollowing ? 1 : 0) {
            guard ContinuousClock.now < end else {
                let window = try #require(self.window.window)
                Issue.record(
                    "\(after): in the Dock \(window.isMiniaturized), seen \(window.occlusionState)")
                return
            }
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(window.isFollowing == isFollowing)
    }

    /// Does this again and again until it has had its effect, and says which one had none.
    func send(
        _ name: String, until isDone: @MainActor () -> Bool, by act: @MainActor () throws -> Void
    ) async throws {
        let end = ContinuousClock.now + .seconds(8)
        while !isDone() {
            guard ContinuousClock.now < end else {
                let window = window.window
                Issue.record(
                    """
                    \(name) does nothing. Chosen: \(chosen ?? "nothing"), key: \(window?.isKeyWindow ?? false), app \
                    active: \(NSApplication.shared.isActive), keyboard: \(String(describing: window?.firstResponder))
                    """)
                return
            }
            try act()
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    func end() {
        window.window?.close()
        try? FileManager.default.removeItem(at: folder)
    }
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
            defer { trial.end() }

            let window = try await trial.open(.disk)
            #expect(trial.wordsSaid == ["The window shows Disk"])
            #expect(window.canBecomeKey)
            #expect(window.styleMask.contains(.resizable))

            // It is open: it only goes to the other view.
            _ = try await trial.open(.health)
            #expect(trial.wordsSaid.last == "The window shows Health")
            #expect(trial.window.window === window)
        }

        @Test(.timeLimit(.minutes(1)))
        func closedItAsksForNothingAndOpensAgainAsItWas() async throws {
            let trial = try Trial()
            defer { trial.end() }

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
            #expect(again === window)
            #expect(again.frame == CGRect(x: 60, y: 70, width: 800, height: 600))
            #expect(trial.wordsSaid.last == "The window shows Hogs")
            try await trial.wait(isFollowing: true, "opened again")
            #expect(try buttons(of: again).map(\.minY) == [18, 18, 18])
        }

        @Test(.timeLimit(.minutes(1)))
        func aNewStartHasTheSizeThePlaceAndTheViewOfTheLast() async throws {
            let first = try Trial()
            defer { first.end() }
            let frame = CGRect(x: 40, y: 150, width: 700, height: 500)
            try await first.open(.health).setFrame(frame, display: true)
            first.window.window?.performClose(nil)

            let second = try Trial(after: first)
            defer { second.end() }
            let window = try await second.open()
            #expect(window.frame == frame)
            #expect(second.wordsSaid == ["The window shows Health"])
        }

        @Test(.timeLimit(.minutes(1)))
        func theLoadViewIsFollowedOnlyWhileItIsSeen() async throws {
            let trial = try Trial()
            defer { trial.end() }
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
            defer { trial.end() }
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

        /// Tab goes on from the sidebar. On the chart Left chooses its last bar.
        @Test(.timeLimit(.minutes(1)))
        func tabReachesTheChart() async throws {
            let trial = try Trial()
            defer { trial.end() }
            let window = try await trial.open(.load)
            window.makeKey()
            try await trial.wait { trial.window.loadContent != nil }

            // A trial of what moves the keyboard here.
            var said: [String] = [
                "everywhere \(NSApplication.shared.isFullKeyboardAccessEnabled)",
                "by itself \(window.autorecalculatesKeyViewLoop)",
            ]
            func name(_ responder: NSResponder?) -> String {
                guard let responder else { return "none" }
                let place = (responder as? NSView).map { $0.convert($0.bounds, to: nil) }
                let number = UInt(bitPattern: ObjectIdentifier(responder).hashValue) % 9973
                return "\(type(of: responder))#\(number) \(place.map { "\($0)" } ?? "")"
            }
            func chain() -> String {
                var names: [String] = []
                var view = window.firstResponder as? NSView
                for _ in 0..<8 {
                    view = view?.nextValidKeyView
                    names.append(name(view))
                }
                return names.joined(separator: " > ")
            }
            func go(_ stage: String, _ act: @MainActor () throws -> Void) async throws {
                said.append("== \(stage): at \(name(window.firstResponder)); next \(chain())")
                for _ in 0..<7 {
                    try act()
                    try await Task.sleep(for: .milliseconds(100))
                    try press(window, "\u{F702}", code: 123)
                    try await Task.sleep(for: .milliseconds(100))
                    let isChart = trial.chosen != nil
                    said.append("\(isChart ? "CHART " : "")\(name(window.firstResponder))")
                    trial.window.loadSession.take(.clear)
                }
            }
            try await Task.sleep(for: .milliseconds(500))
            let tab: @MainActor () throws -> Void = { try self.press(window, "\t", code: 48) }
            try await go("Tab", tab)
            try await go("the next key view", { window.selectNextKeyView(nil) })
            window.recalculateKeyViewLoop()
            try await go("Tab, worked out again", tab)
            window.autorecalculatesKeyViewLoop = true
            try await go("Tab, worked out by itself", tab)
            try await go(
                "Tab of the app",
                { NSApplication.shared.sendEvent(try self.key(window, "\t", code: 48)) })
            Issue.record("\(said.joined(separator: "\n"))")
        }

        /// The chart has the keyboard when the window is closed. Opened again, the arrows go from view to view.
        @Test(.timeLimit(.minutes(1)))
        func openedAgainTheSidebarHasTheKeyboard() async throws {
            let trial = try Trial()
            defer { trial.end() }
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
            _ = try await trial.open()
            window.makeKey()
            try await trial.wait { trial.window.loadContent != nil }

            try await trial.send(
                "Down after the second opening", until: { trial.memory.place.view != .load },
                by: { try press(window, "\u{F701}", code: 125) })
        }

        /// Not when the window is only out of sight. What the view said is dropped with it.
        @Test(.timeLimit(.minutes(1)))
        func theChoiceIsGoneWhenTheViewIsLeftOrTheWindowClosed() async throws {
            let trial = try Trial()
            defer { trial.end() }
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

        /// A click of the pointer here, counted from the top left of the window.
        private func click(_ window: NSWindow, x: Double, y: Double) throws {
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

        private func key(_ window: NSWindow, _ characters: String, code: UInt16) throws -> NSEvent {
            try #require(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                    windowNumber: window.windowNumber, context: nil, characters: characters,
                    charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code))
        }

        private func press(_ window: NSWindow, _ characters: String, code: UInt16) throws {
            window.sendEvent(try key(window, characters, code: code))
        }

        /// In the Dock nobody looks at it, and the keys do not go to it.
        @Test(.timeLimit(.minutes(1)))
        func minimisedItAsksForNothing() async throws {
            let trial = try Trial()
            defer { trial.end() }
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

        /// Nor does anybody under another window. What macOS says of that on GitHub's Mac, where no window counts as seen, it does
        /// not say by itself.
        @Test(.timeLimit(.minutes(1)))
        func itAsksForNothingWhileMacOSSaysThatNobodySeesIt() async throws {
            let trial = try Trial()
            defer { trial.end() }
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
            defer { trial.end() }
            let window = try await trial.open()
            window.performClose(nil)

            trial.window.open()
            trial.window.windowDidChangeOcclusionState(
                Notification(name: NSWindow.didChangeOcclusionStateNotification, object: window))
            #expect(trial.window.isFollowing)
            try await trial.wait { window.isVisible }
        }

        /// A key is pressed until it does something: the sidebar has the keyboard soon after the window is there.
        @Test(.timeLimit(.minutes(1)))
        func theArrowsGoFromViewToView() async throws {
            let trial = try Trial()
            defer { trial.end() }
            let window = try await trial.open(.load)
            window.makeKey()

            for (key, code, last) in [
                ("\u{F701}", UInt16(125), Topic.health), ("\u{F700}", 126, .load),
            ] {
                while trial.memory.place.view != last {
                    let press = try #require(
                        NSEvent.keyEvent(
                            with: .keyDown, location: .zero,
                            modifierFlags: [.numericPad, .function],
                            timestamp: 0, windowNumber: window.windowNumber, context: nil,
                            characters: key, charactersIgnoringModifiers: key, isARepeat: false,
                            keyCode: code))
                    window.sendEvent(press)
                    try await Task.sleep(for: .milliseconds(20))
                }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func aClickOnTheSidebarChoosesTheView() async throws {
            let trial = try Trial()
            defer { trial.end() }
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
            let end = ContinuousClock.now + .seconds(20)
            while window.drags == 0, ContinuousClock.now < end {
                try await Task.sleep(for: .milliseconds(10))
            }
            #expect(window.drags == 1)
        }
    }
}
