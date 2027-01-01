import AppKit
import LanternPretend
import Testing

@testable import LanternKit
@testable import LanternLook

// A click on a notification, on the window of the app: plan 07, *Done when*.

/// An engine on a pretend Mac that has run through an overload of 16 minutes and told a pretend centre of it and of its
/// battery, and a window of the app, which the centre's clicks open. With a folder of its own.
@MainActor
private final class Trial {
    let folder: URL
    let center = PretendNoticeCenter()
    let window: LanternWindow
    let memory: WindowMemory
    private let engine: Engine

    init() async throws {
        keepTheTestsGoing()
        NSApplication.shared.setActivationPolicy(.accessory)
        folder = FileManager.default.temporaryDirectory.appending(
            path: "lantern-test-\(UUID().uuidString)")
        let time = PretendTime()
        var mac = Mac.pretend(
            battery: Battery(cycles: 251, capacityPercent: 78, condition: "Service Recommended"))
        mac.load = PretendReader<Load> {
            let isBusy = (600..<1_560).contains(time.now.elapsed / .seconds(1))
            return Load(
                oneMinute: isBusy ? 189 : 2, fiveMinutes: 2, fifteenMinutes: 2, cores: 10)
        }
        let engine = try Engine(mac: mac, folder: folder, time: time)
        self.engine = engine
        memory = WindowMemory(folder: folder)
        window = LanternWindow(
            engine: AppEngine { engine }, memory: memory, actions: PretendFileActions(),
            settings: .pretend(engine, notices: center))
        await engine.sendNotices(through: Notifier(center, settings: engine.settings))
        // What goes beside a round is over before the next.
        time.beforeEachWait { [weak engine] in await engine?.settle() }
        time.give(.seconds(1_800))
        await engine.run()
        center.listen { [window] in window.open(clicked: $0) }
    }

    /// The user clicks on the notification of this kind.
    func click(_ kind: Notice.Kind) throws {
        center.click(try #require(center.sent.first { $0.kind == kind }))
    }

    /// The time of the peak that is chosen in Load, once it is there.
    func chosenPeak() async throws {
        while window.loadContent?.selection?.title.hasPrefix("Peak, ") != true {
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    /// The engine is over and its record closed before its folder goes.
    func end() async {
        window.window?.close()
        await engine.close()
        try? FileManager.default.removeItem(at: folder)
    }
}

extension OnScreen {
    @MainActor @Suite struct NoticeWindowTests {
        @Test(.timeLimit(.minutes(1)))
        func aClickOnTheOverloadOpensTheWindowOnLoadWithThePeakChosen() async throws {
            let trial = try await Trial()
            defer { await trial.end() }

            try trial.click(.overload)

            try await trial.chosenPeak()
            #expect(trial.window.isOpen)
            #expect(trial.memory.place.view == .load)
            #expect(trial.window.loadContent?.selection?.isOverloaded == true)
        }

        /// The window is open on another view, and then on Load itself.
        @Test(.timeLimit(.minutes(1)))
        func aClickOnTheOverloadTurnsAnOpenWindowToThePeak() async throws {
            let trial = try await Trial()
            defer { await trial.end() }
            trial.window.open(.disk)
            while trial.window.window?.isVisible != true {
                try await Task.sleep(for: .milliseconds(10))
            }

            try trial.click(.overload)
            try await trial.chosenPeak()
            #expect(trial.memory.place.view == .load)

            trial.window.loadSession.take(.clear)
            try trial.click(.overload)
            try await trial.chosenPeak()
        }

        /// The sheet would hide what the notification tells of.
        @Test(.timeLimit(.minutes(1)))
        func aClickOnANotificationTakesTheSettingsSheetAway() async throws {
            let trial = try await Trial()
            defer { await trial.end() }
            trial.window.openSettings()
            while trial.window.settingsSheet == nil
                || trial.window.window?.attachedSheet !== trial.window.settingsSheet
            {
                try await Task.sleep(for: .milliseconds(10))
            }

            try trial.click(.overload)

            #expect(trial.window.settingsSheet == nil)
            try await trial.chosenPeak()
            #expect(trial.window.window?.attachedSheet == nil)
        }

        @Test(.timeLimit(.minutes(1)))
        func aClickOnAWarningOfTheHealthOpensTheWindowOnHealth() async throws {
            let trial = try await Trial()
            defer { await trial.end() }

            try trial.click(.health(.battery))

            while trial.window.healthContent == nil {
                try await Task.sleep(for: .milliseconds(10))
            }
            #expect(trial.window.isOpen)
            #expect(trial.memory.place.view == .health)
        }
    }
}
