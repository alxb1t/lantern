import AppKit
import LanternPretend
import Testing

@testable import LanternKit
@testable import LanternLook

/// The window as the app opens it, on a screen. That is done on GitHub's Mac alone, where nobody looks at it: on a Mac that is in
/// use it would open in front of the user and take the keyboard.
private let nobodyLooks = ProcessInfo.processInfo.environment["CI"] != nil

/// A window of the app with a folder of its own, on a pretend Mac.
@MainActor
private final class Trial {
    let folder: URL
    let engine: Engine
    let window: LanternWindow
    let memory: WindowMemory
    private let words = Words()
    @MainActor private final class Words { var all: [String] = [] }

    init(folder: URL? = nil) throws {
        NSApplication.shared.setActivationPolicy(.accessory)
        let folder =
            folder
            ?? FileManager.default.temporaryDirectory.appending(
                path: "lantern-test-\(UUID().uuidString)")
        self.folder = folder
        let engine = try Engine(mac: .pretend(), folder: folder)
        self.engine = engine
        memory = WindowMemory(folder: folder)
        window = LanternWindow(
            engine: AppEngine { engine }, memory: memory, say: { [words] in words.all.append($0) })
    }

    var wordsSaid: [String] { words.all }

    /// Opens it, and waits until it is there.
    func open(_ view: Topic? = nil) async throws -> MainWindow {
        window.open(view)
        try await wait { window.window?.isVisible == true }
        return try #require(window.window)
    }

    func wait(until isSo: @MainActor () async -> Bool) async throws {
        while await !isSo() { try await Task.sleep(for: .milliseconds(10)) }
    }

    func end() {
        window.window?.close()
        try? FileManager.default.removeItem(at: folder)
    }
}

@Suite(.serialized, .enabled(if: nobodyLooks, "It opens a window"))
@MainActor
struct LanternWindowTests {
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
        try await trial.wait { await trial.engine.openScreens == 1 }
        window.setFrame(CGRect(x: 60, y: 70, width: 800, height: 600), display: true)
        // Command-W, and its button, do this.
        window.performClose(nil)
        #expect(!window.isVisible)
        #expect(!trial.window.isOpen)
        #expect(!trial.window.isFollowing)
        try await trial.wait { await trial.engine.openScreens == 0 }

        let again = try await trial.open()
        #expect(again === window)
        #expect(again.frame == CGRect(x: 60, y: 70, width: 800, height: 600))
        #expect(trial.wordsSaid.last == "The window shows Hogs")
        try await trial.wait { await trial.engine.openScreens == 1 }
    }

    @Test(.timeLimit(.minutes(1)))
    func aNewStartHasTheSizeThePlaceAndTheViewOfTheLast() async throws {
        let first = try Trial()
        defer { first.end() }
        let frame = CGRect(x: 40, y: 50, width: 700, height: 500)
        try await first.open(.health).setFrame(frame, display: true)
        first.window.window?.performClose(nil)

        let second = try Trial(folder: first.folder)
        let window = try await second.open()
        #expect(window.frame == frame)
        #expect(second.wordsSaid == ["The window shows Health"])
        window.close()
    }

    /// In the Dock nobody looks at it.
    @Test(.timeLimit(.minutes(1)))
    func minimisedItAsksForNothing() async throws {
        let trial = try Trial()
        defer { trial.end() }
        let window = try await trial.open()
        try await trial.wait { await trial.engine.openScreens == 1 }

        window.miniaturize(nil)
        try await trial.wait { await trial.engine.openScreens == 0 }
        #expect(trial.window.isOpen)

        trial.window.open()
        try await trial.wait { await trial.engine.openScreens == 1 }
        #expect(!window.isMiniaturized)
    }

    @Test(.timeLimit(.minutes(1)))
    func theArrowsGoFromViewToView() async throws {
        let trial = try Trial()
        defer { trial.end() }
        let window = try await trial.open(.load)
        window.makeKey()
        try await trial.wait { window.firstResponder !== window }

        for _ in 0..<2 {
            let down = try #require(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: [.numericPad, .function],
                    timestamp: 0, windowNumber: window.windowNumber, context: nil,
                    characters: "\u{F701}", charactersIgnoringModifiers: "\u{F701}",
                    isARepeat: false, keyCode: 125))
            window.sendEvent(down)
        }
        try await trial.wait { trial.memory.place.view == .disk }
    }
}
