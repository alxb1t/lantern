import AppKit
import LanternPretend
import Testing

@testable import LanternKit
@testable import LanternLook

// A name or a text that is cut has a tooltip with all of it (plan 14, D8), on the element that VoiceOver reads.

/// Says whether each of these is the tooltip of an element in the window, or stands in one with others.
@MainActor
private func expectTooltips(_ tooltips: [String], in window: NSWindow) async {
    func isThere(_ tooltip: String, _ reading: SpokenReading) -> Bool {
        reading.all.contains { $0.help.contains(tooltip) }
    }
    let reading = await Spoken.read(window) { reading in
        tooltips.allSatisfy { isThere($0, reading) }
    }
    for tooltip in tooltips {
        #expect(isThere(tooltip, reading), "No tooltip \(tooltip). \(reading.list)")
    }
}

extension OnScreen.LanternWindowTests {
    @Test(.timeLimit(.minutes(2)))
    func theNameOfAProcessInHogsHasItsTooltip() async throws {
        let content = HogsScene.processes.content
        let row = try #require(content.processes?.rows.first)
        let window = sceneWindow(.hogs) { $0.hogs = content }
        defer { window.close() }

        await expectTooltips([row.tooltip], in: window)
    }

    @Test(.timeLimit(.minutes(2)))
    func theNameOfAProcessInLoadHasItsTooltip() async throws {
        let content = LoadScene.now.content
        let row = try #require(content.rows.first)
        let window = sceneWindow(.load, height: 900) { $0.load = content }
        defer { window.close() }

        await expectTooltips([row.tooltip], in: window)
    }

    /// The label of a service, and the lines `Runs` and `Defined in` of the opened one.
    @Test(.timeLimit(.minutes(2)))
    func theTextsOfAServiceThatMayBeCutHaveTheirTooltips() async throws {
        let content = HogsScene.services.content
        let services = try #require(content.services)
        let opened = try #require(services.opened)
        let row = try #require(
            services.items.lazy.compactMap { item -> HogsContent.ServiceRow? in
                if case .service(let row) = item { row } else { nil }
            }.first)
        let window = sceneWindow(.hogs, height: 900) { $0.hogs = content }
        defer { window.close() }

        await expectTooltips(
            [row.tooltip, opened.commandTooltip, opened.definedInTooltip], in: window)
    }
}
