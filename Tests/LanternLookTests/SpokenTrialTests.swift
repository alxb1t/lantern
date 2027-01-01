import AppKit
import SwiftUI
import Testing

@testable import LanternLook

// For one look at GitHub's Mac alone: ways to make one element of a control and its stop, each with a stop of its own.

@MainActor private final class Done {
    var isOn = [Bool](repeating: true, count: 9)
    var choice = [Int](repeating: 0, count: 9)
}

private struct Ways: View {
    let done: Done
    @State private var turn = 0
    @FocusState private var focus: Int?
    private let names = ["Auto", "Light", "Dark"]

    var body: some View {
        let _ = turn
        VStack(spacing: 6) {
            Color.clear.frame(width: 100, height: 10).part(0, $focus) { _ in false }
                .accessibilityElement().accessibilityLabel("Way 0")
            ForEach(1..<9, id: \.self) { way in
                HStack {
                    if way < 4 { toggle(way) } else { segments(way) }
                }
            }
        }
        .onAppear { focus = 0 }
    }

    private func isOn(_ way: Int) -> Binding<Bool> {
        Binding(
            get: { done.isOn[way] },
            set: {
                done.isOn[way] = $0
                turn += 1
            })
    }

    private func choice(_ way: Int) -> Binding<Int> {
        Binding(
            get: { done.choice[way] },
            set: {
                done.choice[way] = $0
                turn += 1
            })
    }

    private func step(_ way: Int, _ direction: AccessibilityAdjustmentDirection) {
        let by = direction == .increment ? 1 : -1
        choice(way).wrappedValue = min(max(done.choice[way] + by, 0), 2)
    }

    private func stop(_ way: Int) -> some View { Color.clear.part(way, $focus) { _ in false } }

    @ViewBuilder private func toggle(_ way: Int) -> some View {
        let label = "Way \(way)"
        let control = OnOffSwitch(label, isOn: isOn(way)).focusable(false)
        switch way {
        case 1:
            control.accessibilityHidden(true).background {
                stop(way)
                    .accessibilityElement()
                    .accessibilityLabel(label)
                    .accessibilityValue(isOn(way).wrappedValue ? "on" : "off")
                    .accessibilityAddTraits(.isToggle)
                    .accessibilityAction { isOn(way).wrappedValue.toggle() }
            }
        case 2:
            control.accessibilityHidden(true).background {
                stop(way).accessibilityRepresentation { Toggle(label, isOn: isOn(way)) }
            }
        default:
            // The stop round the control, not behind it.
            control.accessibilityHidden(true)
                .part(way, $focus) { _ in false }
                .accessibilityRepresentation {
                    Toggle(label, isOn: isOn(way)).toggleStyle(.switch)
                }
        }
    }

    @ViewBuilder private func segments(_ way: Int) -> some View {
        let label = "Way \(way)"
        let chosen = names[done.choice[way]]
        let control = SegmentedSwitch(
            label, choices: [0, 1, 2], selection: choice(way), name: { names[$0] }
        ).focusable(false).accessibilityHidden(true)
        switch way {
        case 4:
            control.background {
                stop(way)
                    .accessibilityElement()
                    .accessibilityLabel(label)
                    .accessibilityValue(chosen)
                    .accessibilityAdjustableAction { step(way, $0) }
            }
        case 5:
            control.background {
                stop(way).accessibilityRepresentation {
                    Stepper(
                        label, onIncrement: { step(way, .increment) },
                        onDecrement: { step(way, .decrement) }
                    )
                    .accessibilityValue(chosen)
                }
            }
        case 6:
            control.background {
                stop(way).accessibilityRepresentation {
                    Slider(
                        value: Binding(
                            get: { Double(done.choice[way]) },
                            set: { choice(way).wrappedValue = Int($0.rounded()) }), in: 0...2,
                        step: 1
                    ) { Text(label) }
                    .accessibilityValue(chosen)
                }
            }
        case 7:
            control.background {
                stop(way)
                    .accessibilityElement()
                    .accessibilityLabel(label)
                    .accessibilityValue(Text(chosen))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAdjustableAction { step(way, $0) }
            }
        default:
            control.background {
                stop(way)
                    .accessibilityElement()
                    .accessibilityLabel(label)
                    .accessibilityValue(chosen)
                    .accessibilityAddTraits(.updatesFrequently)
                    .accessibilityAdjustableAction { step(way, $0) }
            }
        }
    }
}

@MainActor private func more(_ element: SpokenElement) -> String {
    var line = "\(element)"
    for name in [
        "accessibilityValueDescription", "accessibilityRoleDescription",
        "accessibilityMinValue", "accessibilityMaxValue",
    ] {
        let selector = NSSelectorFromString(name)
        guard element.object.responds(to: selector),
            let said = element.object.perform(selector)?.takeUnretainedValue()
        else { continue }
        line += " \(name.dropFirst(13))=\"\(said)\""
    }
    return line
}

extension OnScreen.LanternWindowTests {
    @Test(.timeLimit(.minutes(2)))
    func spokenTrialOfTheWays() async throws {
        keepTheTestsGoing()
        NSApplication.shared.setActivationPolicy(.accessory)
        let done = Done()
        let window = MainWindow(Ways(done: done).frame(width: 760, height: 500))
        NSApplication.shared.activate()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        window.layoutIfNeeded()
        defer { window.close() }
        let reading = await Spoken.read(window) { !$0.named("Way 1").isEmpty }
        for element in reading.all { print("SPOKEN ways \(more(element))") }
        for place in 1...9 {
            let before = window.firstResponder
            try? await tryUntil(
                "Tab \(place)", within: .seconds(4), until: { window.firstResponder !== before },
                by: { try press(window, "\t", code: 48) })
            try? await Task.sleep(for: .milliseconds(200))
            let moved = window.firstResponder !== before
            for element in Spoken.focused(in: window).prefix(1) {
                print("SPOKEN ways after Tab \(place), moved \(moved): \(more(element))")
            }
            for element in Spoken.now(window).elements where element.isFocused {
                print("SPOKEN ways after Tab \(place), says so: \(more(element))")
            }
        }
        for way in 1...8 {
            for element in Spoken.now(window).named("Way \(way)") {
                nonisolated(unsafe) let acted = element
                inOwnLoop(for: 0.3, named: "an action") {
                    if acted.canPress { acted.press() } else { acted.increment() }
                }
                print(
                    "SPOKEN ways way \(way) done: on \(done.isOn[way]), choice \(done.choice[way])")
            }
            for element in Spoken.now(window).named("Way \(way)") {
                print("SPOKEN ways way \(way) then: \(more(element))")
            }
        }
        fflush(stdout)
    }
}
