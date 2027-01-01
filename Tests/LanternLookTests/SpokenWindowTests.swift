import AppKit
import LanternPretend
import SwiftUI
import Testing

@testable import LanternKit
@testable import LanternLook

// What VoiceOver is given (plan 14): that each screen gives its elements, and each thing of R10-3 and R10-8 by itself.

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

/// A screen of the app, with one element that it has.
enum SpokenScreen: String, CaseIterable, Sendable {
    case load, processes, services, disk, health, popover, settings

    var element: (name: String, role: String) {
        switch self {
        case .load: ("Next peak", "AXButton")
        case .processes: ("Hogs", "AXHeading")
        case .services: ("Copy path", "AXButton")
        case .disk: ("Rescan", "AXButton")
        case .health: ("Health", "AXHeading")
        case .popover: ("Open Lantern", "AXButton")
        case .settings: ("Done", "AXButton")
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
final class SceneDone {
    var lists: [HogsList] = []
    var periods: [HogsPeriod] = []
    var disk: [DiskStep] = []
}

/// A window of the app with what a pretend scene says in it.
@MainActor
func sceneWindow(
    _ view: Topic, done: SceneDone = SceneDone(), height: Double = 666,
    fill: @MainActor (WindowModel) -> Void
) -> MainWindow {
    keepTheTestsGoing()
    NSApplication.shared.setActivationPolicy(.accessory)
    let model = WindowModel(
        WindowContent(PopoverScene.normal.overview, clock: PopoverScene.clock), view: view,
        steps: WindowSteps(
            takeList: { [done] in done.lists.append($0) },
            takePeriod: { [done] in done.periods.append($0) },
            takeDisk: { [done] in done.disk.append($0) }))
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
        let outside = Outside.pretend(loginItems: login)
        window = LanternWindow(
            engine: AppEngine { engine }, memory: WindowMemory(folder: folder),
            settings: .pretend(engine, outside), outside: outside)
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

        #expect(reading.hasOfSwiftUI, "No element of SwiftUI in any way. \(reading.list)")
        // The switch of SwiftUI stands beside its words and has no label of its own here.
        let switches = reading.elements.filter { $0.subrole == "AXSwitch" }
        #expect(switches.map(\.value) == ["1"], "\(reading.list)")
        let text = try #require(reading.saying("Shuttle").first, "\(reading.list)")
        #expect(text.help == "The shuttle of the loom", "\(reading.list)")
        let button = try #require(reading.named("Spin").first, "\(reading.list)")
        #expect(button.canPress, "\(reading.list)")
        nonisolated(unsafe) let pressed = button
        inOwnLoop(for: 0.3, named: "a press of the button") { pressed.press() }
        _ = await soon { done.presses > 0 }
        #expect(done.presses == 1, "\(reading.list)")
    }

    // Each screen.

    /// The screen gives its elements: one of them is found by its name, with its kind.
    private func expectElement(of screen: SpokenScreen, in window: NSWindow) async {
        let (name, role) = screen.element
        let reading = await Spoken.read(window) { !$0.named(name).isEmpty }
        #expect(reading.named(name).contains { $0.role == role }, "\(reading.list)")
        if screen == .disk {
            // A place has its buttons as actions of its own.
            #expect(
                reading.elements.contains { $0.customActions.contains("Copy path") },
                "\(reading.list)")
        }
    }

    @Test(.timeLimit(.minutes(2)), arguments: SpokenScreen.allCases)
    func aScreenGivesItsElements(screen: SpokenScreen) async throws {
        switch screen {
        case .settings:
            let trial = try SpokenSheet()
            defer { await trial.end() }
            let sheet = try await trial.open()
            await expectElement(of: screen, in: sheet)
        case .popover:
            let window = hosted(
                PopoverView(PopoverContent(PopoverScene.normal.overview)),
                width: PopoverView.size.width, height: PopoverView.size.height)
            defer { window.close() }
            await expectElement(of: screen, in: window)
        case .load, .processes, .services, .disk, .health:
            let view: Topic =
                switch screen {
                case .load: .load
                case .disk: .disk
                case .health: .health
                default: .hogs
                }
            let window = sceneWindow(view, height: 900) { model in
                model.load = LoadScene.peakSelected.content
                model.hogs =
                    (screen == .services ? HogsScene.services : HogsScene.processes).content
                model.disk = DiskScene.scanned.content
                model.health = HealthScene.now.content
            }
            defer { window.close() }
            await expectElement(of: screen, in: window)
        }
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

    /// A switch that macOS has turned off stays to be found, and VoiceOver's press does nothing there.
    @Test(.timeLimit(.minutes(2)))
    func aSwitchThatIsTurnedOffIsFoundOnceAndAPressDoesNothing() async throws {
        let trial = try SpokenSheet()
        defer { await trial.end() }
        trial.login.state = .turnedOff
        let sheet = try await trial.open()
        let label = SpokenControl.login.rawValue

        let reading = await Spoken.read(sheet) { !$0.named(label).isEmpty }
        let found = reading.named(label)
        #expect(found.map(\.value) == ["off"], "\(reading.list)")
        for element in found {
            nonisolated(unsafe) let acted = element
            inOwnLoop(for: 0.3, named: "a press of a switch that is turned off") { acted.press() }
        }

        // What must not come is waited for a while.
        let isAsked = await soon { !trial.login.asked.isEmpty }
        #expect(!isAsked, "Asked of the login items: \(trial.login.asked). \(reading.list)")
    }

    /// With the keyboard elsewhere, a step of VoiceOver brings it along: Right goes on from there. The stop that had the
    /// keyboard may go with what is chosen.
    @Test(.timeLimit(.minutes(2)))
    func aStepOfVoiceOverBringsTheKeyboardAlong() async throws {
        let done = SceneDone()
        let window = sceneWindow(.hogs, done: done) { $0.hogs = HogsScene.processes.content }
        defer { window.close() }
        let name = SpokenControl.period.rawValue
        let reading = await Spoken.read(window) { !$0.named(name).isEmpty }
        let period = try #require(reading.named(name).first, "\(reading.list)")

        nonisolated(unsafe) let acted = period
        inOwnLoop(for: 0.3, named: "a step of the period") { acted.increment() }
        try await wait(for: "the step") { !done.periods.isEmpty }

        // The content stays as it was, so Right asks for the same again.
        try await tryUntil(
            "Right goes on from the period",
            state: { "Keyboard: \(String(describing: window.firstResponder))" },
            until: { done.periods.count > 1 },
            by: { try press(window, "\u{F703}", code: 124) })
        #expect(done.periods.allSatisfy { $0 == .week }, "\(done.periods)")
    }

    // R10-8.

    /// The one element with this word has the words of these texts and no other, as those of a mark would be. One of
    /// another kind than `role`, where that is given, is none of them.
    private func expectOne(
        with word: String, role: String? = nil, saying texts: [String], in window: NSWindow
    ) async throws {
        func those(in reading: SpokenReading) -> [SpokenElement] {
            reading.saying(word).filter { role == nil || $0.role == role }
        }
        let reading = await Spoken.read(window) { !those(in: $0).isEmpty }
        let found = those(in: reading)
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
        let content = LoadScene.peakSelected.content
        #expect(content.selection?.isOverloaded == true)
        // Wide enough for the word. Where it has no room, the mark stands alone and is called by the same word.
        let window = hosted(LoadView(content: content), width: 700)
        defer { window.close() }

        // The chart says the word too, in its value, with the rest of the peak that is chosen.
        try await expectOne(
            with: LoadContent.Selection.overloaded, role: "AXStaticText",
            saying: [LoadContent.Selection.overloaded], in: window)
        // And no other: a mark that is called by the word would be one more.
        let reading = await Spoken.read(window)
        #expect(
            reading.saying(LoadContent.Selection.overloaded).map(\.role).sorted()
                == ["AXStaticText", "AXUnknown"], "\(reading.list)")
    }

    @Test(.timeLimit(.minutes(2)))
    func aKeyOfTheDiskBarWithAStateSaysItsTitleItsSizeAndItsWord() async throws {
        let panel = try #require(DiskScene.crowded.panel)
        let key = try #require(panel.key.first { $0.word != nil })
        let word = try #require(key.word)
        // With both, the key has its mark beside the word.
        #expect(key.status != nil)
        let window = hosted(DiskPanel(panel: panel, pointed: nil, point: { _, _ in }), height: 200)
        defer { window.close() }

        try await expectOne(with: key.title, saying: [key.title, key.size, word], in: window)
    }
}
