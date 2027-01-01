import AppKit
import LanternPretend
import SwiftUI
import Testing

@testable import LanternKit
@testable import LanternLook

// What VoiceOver is given (plan 14). The first tests print each screen into the log, and the others say each by itself
// whether one thing of R10-3 and R10-8 holds.

/// A switch or a segmented control that the keyboard stops at.
enum SpokenControl: String, CaseIterable, Sendable {
    case login = "Start at login"
    case appearance = "Appearance"
    case overload = "Sustained overload"
    case health = "Health warning"
    case list = "List"
    case period = "Period"
    case sortBy = "Sort by"

    static let switches: [SpokenControl] = [.login, .overload, .health]
    static let segmented: [SpokenControl] = [.appearance, .list, .period, .sortBy]

    var isSwitch: Bool { Self.switches.contains(self) }

    /// What it shows at first, on a pretend Mac and in the scenes.
    var valueAtFirst: [String] {
        switch self {
        case .login: ["0", "off"]
        case .overload, .health: ["1", "on"]
        case .appearance: [Appearance.auto.name]
        case .list: [HogsList.processes.name]
        case .period: [HogsPeriod.day.name]
        case .sortBy: [DiskSort.size.name]
        }
    }
}

/// The window or the sheet that a control stands in.
@MainActor
private struct Stage {
    let window: NSWindow
    /// The keys from where the keyboard is at first to the control: Tab, or Shift-Tab where it says so.
    let keys: [Bool]
    /// Whether what Space, Left or Right change there has changed.
    let isChanged: @MainActor () -> Bool
    let end: @MainActor () async -> Void
}

/// What was done in a window with a scene in it.
@MainActor
private final class SceneDone {
    var lists: [HogsList] = []
    var periods: [HogsPeriod] = []
    var disk: [DiskStep] = []
}

/// A window of the app with what a pretend scene says in it.
@MainActor
private func sceneWindow(
    _ view: Topic, done: SceneDone = SceneDone(), height: Double = 666,
    fill: @MainActor (WindowModel) -> Void
) -> MainWindow {
    keepTheTestsGoing()
    NSApplication.shared.setActivationPolicy(.accessory)
    let model = WindowModel(
        WindowContent(PopoverScene.normal.overview, clock: PopoverScene.clock), view: view,
        takeList: { [done] in done.lists.append($0) },
        takePeriod: { [done] in done.periods.append($0) },
        takeDisk: { [done] in done.disk.append($0) })
    fill(model)
    let window = MainWindow(WindowView(model))
    window.setContentSize(NSSize(width: 760, height: height))
    NSApplication.shared.activate()
    window.makeKeyAndOrderFront(nil)
    window.orderFrontRegardless()
    window.layoutIfNeeded()
    return window
}

/// A small view in a window of its own.
@MainActor
private func hosted(_ view: some View, width: Double = 600, height: Double = 700) -> NSWindow {
    keepTheTestsGoing()
    NSApplication.shared.setActivationPolicy(.accessory)
    let window = NSWindow(
        contentRect: CGRect(x: 0, y: 0, width: width, height: height), styleMask: [.titled],
        backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = NSHostingView(
        rootView: view.frame(width: width, height: height, alignment: .topLeading))
    window.orderFrontRegardless()
    window.layoutIfNeeded()
    return window
}

/// The window of the app with its settings sheet, on a pretend Mac.
@MainActor
private final class SpokenSheet {
    let folder: URL
    let engine: Engine
    let login = PretendLoginItems()
    let window: LanternWindow

    init() throws {
        keepTheTestsGoing()
        NSApplication.shared.setActivationPolicy(.accessory)
        folder = FileManager.default.temporaryDirectory.appending(
            path: "lantern-test-\(UUID().uuidString)")
        let engine = try Engine(mac: .pretend(), folder: folder)
        self.engine = engine
        window = LanternWindow(
            engine: AppEngine { engine }, memory: WindowMemory(folder: folder),
            actions: PretendFileActions(), settings: .pretend(engine, login: login))
    }

    var settings: LanternKit.Settings { engine.settings.now }

    func open() async throws -> SettingsSheet {
        window.open(.load)
        try await wait(for: "the window") { window.window?.isVisible == true }
        window.openSettings()
        try await wait(for: "the sheet") {
            window.settingsSheet != nil && window.window?.attachedSheet === window.settingsSheet
        }
        let sheet = try #require(window.settingsSheet)
        sheet.makeKey()
        return sheet
    }

    func end() async {
        window.closeSettings()
        window.window?.close()
        await engine.close()
        try? FileManager.default.removeItem(at: folder)
    }
}

/// Puts the control on the screen.
@MainActor
private func makeStage(_ control: SpokenControl) async throws -> Stage {
    switch control {
    case .login, .appearance, .overload, .health:
        let trial = try SpokenSheet()
        let sheet: SettingsSheet
        do { sheet = try await trial.open() } catch {
            await trial.end()
            throw error
        }
        // The keyboard is on `Start at login` at first: Tab away and back for that one.
        let keys: [Bool] =
            switch control {
            case .login: [false, true]
            case .appearance: [false]
            case .overload: [false, false]
            default: [false, false, false]
            }
        return Stage(
            window: sheet, keys: keys,
            isChanged: {
                switch control {
                case .login: !trial.login.asked.isEmpty
                case .appearance: trial.settings.appearance != .auto
                case .overload: !trial.settings.tellsOfOverload
                default: !trial.settings.tellsOfHealth
                }
            }, end: { await trial.end() })
    case .list, .period, .sortBy:
        let done = SceneDone()
        let window = sceneWindow(control == .sortBy ? .disk : .hogs, done: done) { model in
            model.hogs = HogsScene.processes.content
            model.disk = DiskScene.scanned.content
        }
        // From the views: the settings, then the stops of the header and of the view.
        let tabs =
            switch control {
            case .list: 2
            case .period: 3
            default: 4
            }
        return Stage(
            window: window, keys: Array(repeating: false, count: tabs),
            isChanged: {
                switch control {
                case .list: !done.lists.isEmpty
                case .period: !done.periods.isEmpty
                default: !done.disk.isEmpty
                }
            }, end: { window.close() })
    }
}

/// Waits a while for what may never come, and says whether it did.
@MainActor
private func soon(_ isSo: @MainActor () -> Bool) async -> Bool {
    let end = ContinuousClock.now + .seconds(3)
    while !isSo() {
        guard ContinuousClock.now < end else { return false }
        try? await Task.sleep(for: .milliseconds(50))
    }
    return true
}

extension OnScreen.LanternWindowTests {
    // The reader itself.

    /// Where this fails, no other test of this file says anything: the reader gets no element of SwiftUI, or its actions
    /// do not reach it.
    @Test(.timeLimit(.minutes(2)))
    func theReaderFindsTheElementsOfASmallViewAndPressesItsButton() async throws {
        @MainActor final class Done { var presses = 0 }
        let done = Done()
        let window = hosted(
            VStack {
                Button("Spin") { done.presses += 1 }
                Toggle("Weave", isOn: .constant(true)).toggleStyle(.switch)
                Text("Shuttle").help("The shuttle of the loom")
            }, width: 300, height: 200)
        defer { window.close() }

        let reading = await Spoken.read(window) { !$0.saying("Shuttle").isEmpty }
        reading.print(as: "small view")

        #expect(reading.hasOfSwiftUI, "No element of SwiftUI in any way. \(reading.list)")
        #expect(reading.named("Weave").count == 1, "\(reading.list)")
        let text = try #require(reading.saying("Shuttle").first, "\(reading.list)")
        #expect(text.help == "The shuttle of the loom", "\(reading.list)")
        let button = try #require(reading.named("Spin").first, "\(reading.list)")
        #expect(button.canPress, "\(reading.list)")
        nonisolated(unsafe) let pressed = button
        inOwnLoop(for: 0.3, named: "a press of the button") { pressed.press() }
        _ = await soon { done.presses > 0 }
        #expect(done.presses == 1, "\(reading.list)")
    }

    // Each screen into the log. These never fail for what they find.

    /// Prints what is read, and where the keyboard is.
    private func printSpoken(_ screen: String, _ window: NSWindow) async {
        let reading = await Spoken.read(window)
        reading.print(as: screen)
        for element in Spoken.focused(in: window) {
            print("SPOKEN \(screen) keyboard: \(element)")
        }
        fflush(stdout)
    }

    @Test(.timeLimit(.minutes(2)))
    func theSettingsSheetIsPrintedAsItIsRead() async throws {
        let trial = try SpokenSheet()
        defer { await trial.end() }
        let sheet = try await trial.open()
        await printSpoken("settings", sheet)
    }

    @Test(.timeLimit(.minutes(2)))
    func loadWithAPeakChosenIsPrintedAsItIsRead() async throws {
        let window = sceneWindow(.load, height: 900) { $0.load = LoadScene.peakSelected.content }
        defer { window.close() }
        await printSpoken("load", window)
    }

    @Test(.timeLimit(.minutes(2)))
    func hogsProcessesIsPrintedAsItIsRead() async throws {
        let window = sceneWindow(.hogs) { $0.hogs = HogsScene.processes.content }
        defer { window.close() }
        await printSpoken("hogs-processes", window)
    }

    @Test(.timeLimit(.minutes(2)))
    func hogsServicesWithOneOpenedIsPrintedAsItIsRead() async throws {
        let window = sceneWindow(.hogs, height: 900) { $0.hogs = HogsScene.services.content }
        defer { window.close() }
        await printSpoken("hogs-services", window)
    }

    @Test(.timeLimit(.minutes(2)))
    func diskWithProjectsIsPrintedAsItIsRead() async throws {
        let window = sceneWindow(.disk, height: 900) { $0.disk = DiskScene.scanned.content }
        defer { window.close() }
        await printSpoken("disk", window)
    }

    @Test(.timeLimit(.minutes(2)))
    func healthIsPrintedAsItIsRead() async throws {
        let window = sceneWindow(.health, height: 900) { $0.health = HealthScene.now.content }
        defer { window.close() }
        await printSpoken("health", window)
    }

    @Test(.timeLimit(.minutes(2)))
    func thePopoverIsPrintedAsItIsRead() async throws {
        let window = hosted(
            PopoverView(PopoverContent(PopoverScene.normal.overview)),
            width: PopoverView.size.width, height: PopoverView.size.height)
        defer { window.close() }
        await printSpoken("popover", window)
    }

    // R10-3.

    @Test(.timeLimit(.minutes(2)), arguments: SpokenControl.allCases)
    func aControlIsFoundOnceAmongTheElements(control: SpokenControl) async throws {
        let stage = try await makeStage(control)
        defer { await stage.end() }

        let reading = await Spoken.read(stage.window) { !$0.named(control.rawValue).isEmpty }

        #expect(reading.named(control.rawValue).count == 1, "\(reading.list)")
    }

    @Test(.timeLimit(.minutes(2)), arguments: SpokenControl.switches)
    func aSwitchHasItsValueAndTheKindOfASwitch(control: SpokenControl) async throws {
        let stage = try await makeStage(control)
        defer { await stage.end() }

        let reading = await Spoken.read(stage.window) { !$0.named(control.rawValue).isEmpty }

        let found = reading.named(control.rawValue)
        let kinds = ["AXCheckBox", "AXSwitch", "AXToggle"]
        #expect(
            found.contains {
                control.valueAtFirst.contains($0.value)
                    && (kinds.contains($0.role) || kinds.contains($0.subrole))
            }, "\(reading.list)")
    }

    @Test(.timeLimit(.minutes(2)), arguments: SpokenControl.segmented)
    func aSegmentedControlHasItsChoiceAsValueAndCanBeStepped(control: SpokenControl) async throws {
        let stage = try await makeStage(control)
        defer { await stage.end() }

        let reading = await Spoken.read(stage.window) { !$0.named(control.rawValue).isEmpty }

        #expect(
            reading.named(control.rawValue).contains {
                control.valueAtFirst.contains($0.value) && $0.canStep
            }, "\(reading.list)")
    }

    /// A press of a switch, a step of a segmented control.
    @Test(.timeLimit(.minutes(2)), arguments: SpokenControl.allCases)
    func theActionOfAControlChangesWhatItsKeysChange(control: SpokenControl) async throws {
        let stage = try await makeStage(control)
        defer { await stage.end() }

        let reading = await Spoken.read(stage.window) { !$0.named(control.rawValue).isEmpty }
        let able = reading.named(control.rawValue).filter {
            control.isSwitch ? $0.canPress : $0.canStep
        }
        for element in able where !stage.isChanged() {
            nonisolated(unsafe) let acted = element
            inOwnLoop(for: 0.3, named: "the action of \(control.rawValue)") {
                _ = control.isSwitch ? acted.press() : acted.increment()
            }
            _ = await soon { stage.isChanged() }
        }

        #expect(stage.isChanged(), "\(able.count) elements with the action. \(reading.list)")
    }

    @Test(.timeLimit(.minutes(2)), arguments: SpokenControl.allCases)
    func afterTabVoiceOverIsAtTheControlThatHasTheKeyboard(control: SpokenControl) async throws {
        let stage = try await makeStage(control)
        defer { await stage.end() }
        let window = stage.window
        _ = await Spoken.read(window) { !$0.named(control.rawValue).isEmpty }
        try await wait(for: "the keyboard") { window.firstResponder !== window }

        for (place, isBack) in stage.keys.enumerated() {
            let before = window.firstResponder
            try await tryUntil(
                "Tab \(place + 1) moves the keyboard",
                state: { "Keyboard: \(String(describing: window.firstResponder))" },
                until: { window.firstResponder !== before },
                by: {
                    try press(
                        window, isBack ? "\u{19}" : "\t", code: 48, isBack ? .shift : [])
                })
        }

        /// What VoiceOver can be at: what is given as focused, and what says that it is.
        func heard() -> [SpokenElement] {
            Spoken.focused(in: window) + Spoken.now(window).elements.filter(\.isFocused)
        }
        func isThere() -> Bool {
            heard().contains {
                $0.name == control.rawValue && (control.isSwitch ? $0.canPress : $0.canStep)
            }
        }
        _ = await soon(isThere)

        let found = heard().map(\.description).joined(separator: "\n")
        #expect(isThere(), "With the keyboard:\n\(found)\n\(Spoken.now(window).list)")
    }

    // R10-8.

    /// The one element with this word has the words of these texts and no other, as those of a mark would be.
    private func expectOne(
        with word: String, saying texts: [String], in window: NSWindow
    ) async throws {
        let reading = await Spoken.read(window) { !$0.saying(word).isEmpty }
        let found = reading.saying(word)
        #expect(found.count == 1, "\(reading.list)")
        #expect(
            found.first?.words == texts.flatMap { SpokenElement.words(of: $0) }, "\(reading.list)")
    }

    @Test(.timeLimit(.minutes(2)))
    func theFigureOfAnOverloadedLoadIsOneElementWithoutAWordOfItsMark() async throws {
        let content = LoadContent(
            LoadScene.now.day, PopoverScene.warnings.overview.now, clock: PopoverScene.clock)
        let figure = try #require(content.figure)
        #expect(figure.mark != nil)
        let window = hosted(LoadView(content: content))
        defer { window.close() }

        try await expectOne(
            with: "against", saying: [figure.number, figure.level, figure.words], in: window)
    }

    @Test(.timeLimit(.minutes(2)))
    func theWordOfAPeakIsSaidWithoutAWordOfItsMark() async throws {
        let window = hosted(LoadView(content: LoadScene.peakSelected.content))
        defer { window.close() }

        try await expectOne(
            with: LoadContent.Selection.overloaded,
            saying: [LoadContent.Selection.overloaded], in: window)
    }

    @Test(.timeLimit(.minutes(2)))
    func aKeyOfTheDiskBarWithAStateSaysItsTitleItsSizeAndItsWord() async throws {
        let panel = try #require(DiskScene.crowded.panel)
        let key = try #require(panel.key.first { $0.word != nil })
        let word = try #require(key.word)
        let window = hosted(DiskPanel(panel: panel, pointed: nil, point: { _, _ in }), height: 200)
        defer { window.close() }

        try await expectOne(with: key.title, saying: [key.title, key.size, word], in: window)
    }
}
