import AppKit
import LanternKit
import SwiftUI
import Testing

@testable import LanternLook

/// The settings sheet as macOS lays it out, in a window that is never shown, with what is done there.
@MainActor
private final class LaidOut {
    let window: NSWindow
    private(set) var model: SettingsModel!
    private(set) var taken: [SettingsStep] = []

    init(_ content: SettingsContent = SettingsContent()) {
        window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 420, height: 100), styleMask: .borderless,
            backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        model = SettingsModel(content, windowHeight: 520) { [weak self] in self?.taken.append($0) }
        window.setContentSize(CGSize(width: 420, height: model.height))
        window.contentView = NSHostingView(rootView: SettingsView(model))
        window.contentView?.layoutSubtreeIfNeeded()
    }

    /// The controls of this kind, from the top down.
    func all<Control: NSView>(_ kind: Control.Type) -> [Control] {
        func below(_ view: NSView) -> [Control] {
            (view as? Control).map { [$0] } ?? view.subviews.flatMap(below)
        }
        return below(window.contentView ?? NSView()).sorted { box($0).maxY > box($1).maxY }
    }

    /// Where it stands, counted from the lower left of the sheet.
    func box(_ view: NSView) -> CGRect { view.convert(view.bounds, to: nil) }

    /// The segmented control of the sheet, once macOS has made it.
    func segments() async throws -> NSSegmentedControl {
        try await wait(for: "the segmented control") { !all(NSSegmentedControl.self).isEmpty }
        return try #require(all(NSSegmentedControl.self).first)
    }
}

/// Plan 09, *Done when*: the keyboard reaches the control of the appearance between `Start at login` and the first
/// switch of the notifications. A switch that macOS disables while the keyboard is on it hands the keyboard on to the
/// next stop that is sure to take it. After `Start at login` that is the control of the appearance, where a first look
/// of the same state has it too, and not `Add folder`, past the appearance and the notifications.
@Test func aSwitchThatIsDisabledUnderTheKeyboardHandsItOnToTheNextStop() {
    typealias Stop = SettingsView.Stop

    #expect(Stop.next(afterDisabled: .login, isLoginNewlyOff: true) == .appearance)
    // macOS may have taken the keyboard from the switch before the sheet hears of it.
    #expect(Stop.next(afterDisabled: nil, isLoginNewlyOff: true) == .appearance)
    // From the notifications on it is as it was (plan 07).
    #expect(Stop.next(afterDisabled: .overload, isLoginNewlyOff: false) == .add)
    #expect(Stop.next(afterDisabled: .health, isLoginNewlyOff: false) == .add)
    #expect(Stop.next(afterDisabled: nil, isLoginNewlyOff: false) == .add)
    // Both at once, with the keyboard on a switch of the notifications: the login was not what it was on.
    #expect(Stop.next(afterDisabled: .overload, isLoginNewlyOff: true) == .add)
}

/// Plan 09, D3: the row `Appearance` under `Start at login`, with the system's segmented control at its right.
@MainActor
@Test(.timeLimit(.minutes(1)), arguments: Appearance.allCases)
func theRowOfTheAppearanceHasItsThreeSegmentsAndWhatIsChosen(choice: Appearance) async throws {
    let sheet = LaidOut(SettingsContent(appearance: choice))
    defer { sheet.window.close() }

    let control = try await sheet.segments()

    #expect(sheet.all(NSSegmentedControl.self).count == 1)
    #expect(control.accessibilityLabel() == "Appearance")
    #expect(control.segmentCount == 3)
    #expect((0..<3).map { control.label(forSegment: $0) } == ["Auto", "Light", "Dark"])
    #expect(control.selectedSegment == Appearance.allCases.firstIndex(of: choice))
    #expect(control.isEnabled)
}

/// The row is 38 high and begins 39 under the top of `Start at login`, which is 44 under that of the sheet. The control
/// ends 22 from the right edge, as the switches do.
@MainActor
@Test(.timeLimit(.minutes(1)))
func theControlOfTheAppearanceStandsInTheMiddleOfItsRowAtTheRight() async throws {
    let sheet = LaidOut()
    defer { sheet.window.close() }
    let control = try await sheet.segments()
    try await wait(for: "the three switches") { sheet.all(NSSwitch.self).count == 3 }
    let high = sheet.window.frame.height
    #expect(high == 360)

    try await wait(for: "the controls in their places") {
        sheet.box(control).width > 0
            && sheet.all(NSSwitch.self).allSatisfy { sheet.box($0).width > 0 }
    }
    let box = sheet.box(control)
    #expect(abs(high - box.midY - (44 + 39 + 19)) <= 1, "It stands at \(box) in \(high)")
    #expect(abs(box.maxX - (420 - 22)) <= 1, "It stands at \(box)")
    // Between `Start at login` and the first switch of the notifications.
    let switches = sheet.all(NSSwitch.self).map { sheet.box($0).midY }
    #expect(switches[0] > box.midY && box.midY > switches[1])
    #expect(abs(high - switches[0] - (44 + 19)) <= 1)
    // The heading and its two rows stand 39 further down than before the row.
    #expect(abs(high - switches[1] - (44 + 39 + 38 + 34 + 19)) <= 1)
}

/// Under a `Start at login` that macOS has turned off: its line, 6 of room and the hairline, then the row. The control
/// takes a press all the same.
@MainActor
@Test(.timeLimit(.minutes(1)))
func underALoginThatIsTurnedOffTheRowStandsBelowTheLineOfTheRefusal() async throws {
    let sheet = LaidOut(SettingsContent(startsAtLogin: false, isLoginTurnedOff: true))
    defer { sheet.window.close() }
    let control = try await sheet.segments()
    let high = sheet.window.frame.height
    #expect(high == 382)

    try await wait(for: "the control in its place") { sheet.box(control).width > 0 }
    let box = sheet.box(control)
    #expect(abs(high - box.midY - (44 + 38 + 22 + 1 + 19)) <= 1, "It stands at \(box) in \(high)")
    #expect(control.isEnabled)
}

/// A press on a segment is a step of the sheet, and the control shows what the sheet says from then on.
@MainActor
@Test(.timeLimit(.minutes(1)))
func aSegmentThatIsChosenAsksForItsAppearanceAndTheControlFollowsTheSheet() async throws {
    let sheet = LaidOut()
    defer { sheet.window.close() }
    let control = try await sheet.segments()

    control.selectedSegment = 2
    #expect(control.sendAction(control.action, to: control.target))
    #expect(sheet.taken == [.appearance(.dark)])

    control.selectedSegment = 1
    #expect(control.sendAction(control.action, to: control.target))
    #expect(sheet.taken == [.appearance(.dark), .appearance(.light)])

    // The answer of the app comes back as what the sheet says.
    sheet.model.content.appearance = .auto
    try await wait(for: "the control on Auto") { control.selectedSegment == 0 }
}
