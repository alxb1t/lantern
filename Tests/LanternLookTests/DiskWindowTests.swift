import AppKit
import LanternPretend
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

    init(_ scene: DiskScene, height: Double) {
        keepTheTestsGoing()
        NSApplication.shared.setActivationPolicy(.accessory)
        model = WindowModel(
            WindowContent(scene.overview, clock: PopoverScene.clock), view: .disk,
            openSettings: { [done] in done.settings += 1 },
            takeDisk: { [done] in done.steps.append($0) })
        model.disk = scene.content
        window = MainWindow(WindowView(model))
        window.setContentSize(NSSize(width: 760, height: height))
        NSApplication.shared.activate()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        window.layoutIfNeeded()
    }

    var steps: [DiskStep] { done.steps }
    var settings: Int { done.settings }
    func forget() { done.steps = [] }

    /// Does this again and again until it has had its effect, and says which one had none.
    func send(
        _ name: String, until isDone: @MainActor () -> Bool, by act: @MainActor () throws -> Void
    ) async throws {
        let end = ContinuousClock.now + .seconds(8)
        while !isDone() {
            guard ContinuousClock.now < end else {
                Issue.record(
                    """
                    \(name) does nothing. Done: \(steps), key: \(window.isKeyWindow), keyboard: \
                    \(String(describing: window.firstResponder))
                    """)
                return
            }
            try act()
            try await Task.sleep(for: .milliseconds(50))
        }
    }
}

private let toolCaches = "\(Mac.pretendHome)/.cache"
private let appCaches = "\(Mac.pretendHome)/Library/Caches"
private let ollama = "\(Mac.pretendHome)/.ollama/models"

extension OnScreen.LanternWindowTests {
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
        try click(trial.window, x: 700, y: 24)
        // A click that does something shows that the clicks arrive.
        try await trial.send(
            "a click on Size", until: { trial.steps.contains(.sort(.size)) },
            by: {
                let control = try #require(segments("Sort by", in: trial.window))
                try click(control, across: 0.25)
            })
        #expect(!trial.steps.contains(.rescan))
    }

    /// Tab goes from the sidebar to `Rescan`, to the known places, to the switch and to the projects, and Shift-Tab back.
    @Test(.timeLimit(.minutes(1)))
    func theKeyboardGoesThroughDisk() async throws {
        let trial = DiskTrial(.scanned, height: 666)
        defer { trial.window.close() }
        let window = trial.window
        // The sidebar has the keyboard soon after the window is there.
        try await Task.sleep(for: .milliseconds(100))
        for _ in 0..<500 where window.firstResponder === window {
            try await Task.sleep(for: .milliseconds(10))
        }
        func tab(_ name: String, back: Bool = false) async throws {
            let before = window.firstResponder
            try await trial.send(
                name, until: { window.firstResponder !== before },
                by: { try press(window, back ? "\u{19}" : "\t", code: 48, back ? .shift : []) })
        }
        func expect(_ step: DiskStep, _ characters: String, code: UInt16) async throws {
            trial.forget()
            try await trial.send(
                "the key for \(step)", until: { trial.steps.contains(step) },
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
}
