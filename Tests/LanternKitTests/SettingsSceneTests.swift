import Foundation
import LanternPretend
import Testing

@testable import LanternKit

// The states of the settings sheet that are drawn, each held against its frame: plan 09 gives every frame of the sheet
// the row `Appearance`.

/// The sheet of a frame, as its page writes it.
private struct Frame {
    /// All that is written in it, in the order of the page.
    let texts: [String]
    /// Each switch from the top down: its label, whether it is on, and whether it is disabled.
    let switches: [Switch]
    /// The labels of the groups of segments.
    let groups: [String]
    /// What each segment reads, and whether it is the chosen one.
    let segments: [Segment]

    struct Switch: Equatable {
        let label: String
        let isOn: Bool
        let isDisabled: Bool
    }

    struct Segment: Equatable {
        let name: String
        let isChosen: Bool
    }

    init(_ scene: SettingsScene, look: String) throws {
        let file = packageFolder.appending(path: "docs/design/html/\(scene.frame).\(look).html")
        let page = try String(contentsOf: file, encoding: .utf8)
        let sheet = try #require(page.range(of: "role=\"dialog\" aria-label=\"Settings\""))
        let html = page[sheet.upperBound...]
        texts = html.matches(of: />([^<>]+)</).map {
            $0.1.trimmingCharacters(in: .whitespacesAndNewlines)
        }.filter { !$0.isEmpty }
        switches = html.matches(
            of: /role="switch" aria-checked="(true|false)" aria-label="([^"]*)" (disabled)?/
        ).map { Switch(label: String($0.2), isOn: $0.1 == "true", isDisabled: $0.3 != nil) }
        groups = html.matches(of: /role="group" aria-label="([^"]*)"/).map { String($0.1) }
        segments = html.matches(of: /aria-pressed="(true|false)"[^>]*>([^<]*)</).map {
            Segment(name: String($0.2), isChosen: $0.1 == "true")
        }
    }
}

@Test(arguments: SettingsScene.allCases, ["dark", "light"])
func eachFrameOfTheSheetHasTheRowOfTheAppearanceAsItsStateSaysIt(
    scene: SettingsScene, look: String
) throws {
    let content = scene.content
    let frame = try Frame(scene, look: look)

    // The row stands under `Start at login` and its line, and over the notifications.
    let refusal = SettingsContent.turnedOff
    let folders = content.folders.map(\.name)
    #expect(
        frame.texts
            == ["Settings", "Start at login"] + (content.isLoginTurnedOff ? [refusal] : [])
            + [SettingsContent.appearanceTitle] + Appearance.allCases.map(\.name)
            + ["Notifications", "Sustained overload", "Health warning"]
            + (content.areNoticesTurnedOff ? [refusal] : [])
            + ["Folders that hold my code projects"] + folders + ["Add folder", "Done"])
    // The control has the name of its row, and the pictures are drawn with `Auto` chosen (plan 09, D7).
    #expect(frame.groups == [SettingsContent.appearanceTitle])
    #expect(content.appearance == .auto)
    #expect(
        frame.segments
            == Appearance.allCases.map {
                Frame.Segment(name: $0.name, isChosen: $0 == content.appearance)
            })
    #expect(
        frame.switches == [
            Frame.Switch(
                label: "Start at login", isOn: content.startsAtLogin,
                isDisabled: content.isLoginTurnedOff),
            Frame.Switch(
                label: "Sustained overload", isOn: content.tellsOfOverload,
                isDisabled: content.areNoticesTurnedOff),
            Frame.Switch(
                label: "Health warning", isOn: content.tellsOfHealth,
                isDisabled: content.areNoticesTurnedOff),
        ])
}
