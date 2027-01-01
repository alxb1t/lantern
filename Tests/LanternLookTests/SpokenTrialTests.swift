import AppKit
import SwiftUI
import Testing

@testable import LanternLook

// For one look at GitHub's Mac alone: three ways to make one element of a control and its stop.

private struct OneElement: View {
    let way: Int
    @State private var isOn = true
    @State private var choice = 0
    @FocusState private var focus: Int?
    private var names: [String] { ["Size", "Untouched"] }

    var body: some View {
        VStack {
            Color.clear.frame(height: 10).part(0, $focus) { _ in false }
            theSwitch
            theSegments
        }
        .onAppear { focus = 0 }
    }

    private var toggle: some View {
        OnOffSwitch("Weave", isOn: $isOn).focusable(false)
    }

    private var segments: some View {
        SegmentedSwitch(
            "Sort", choices: [0, 1], selection: $choice, name: { names[$0] }
        )
        .focusable(false)
    }

    @ViewBuilder private var theSwitch: some View {
        switch way {
        case 1:
            // The stop is the element, and the control is hidden.
            toggle.accessibilityHidden(true)
                .background {
                    Color.clear.part(1, $focus) { _ in false }
                        .accessibilityElement()
                        .accessibilityLabel("Weave")
                        .accessibilityValue(isOn ? "on" : "off")
                        .accessibilityAddTraits(.isToggle)
                        .accessibilityAction { isOn.toggle() }
                }
        case 2:
            // The stop stands for a real switch.
            toggle.accessibilityHidden(true)
                .background {
                    Color.clear.part(1, $focus) { _ in false }
                        .accessibilityRepresentation { Toggle("Weave", isOn: $isOn) }
                }
        default:
            // One element round both.
            toggle
                .background { Color.clear.part(1, $focus) { _ in false } }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Weave")
                .accessibilityValue(isOn ? "on" : "off")
                .accessibilityAddTraits(.isToggle)
                .accessibilityAction { isOn.toggle() }
        }
    }

    private func step(_ direction: AccessibilityAdjustmentDirection) {
        switch direction {
        case .increment: choice = 1
        case .decrement: choice = 0
        @unknown default: break
        }
    }

    @ViewBuilder private var theSegments: some View {
        switch way {
        case 1:
            segments.accessibilityHidden(true)
                .background {
                    Color.clear.part(2, $focus) { _ in false }
                        .accessibilityElement()
                        .accessibilityLabel("Sort")
                        .accessibilityValue(names[choice])
                        .accessibilityAdjustableAction(step)
                }
        case 2:
            segments.accessibilityHidden(true)
                .background {
                    Color.clear.part(2, $focus) { _ in false }
                        .accessibilityRepresentation {
                            Picker("Sort", selection: $choice) {
                                Text("Size").tag(0)
                                Text("Untouched").tag(1)
                            }
                        }
                }
        default:
            segments
                .background { Color.clear.part(2, $focus) { _ in false } }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Sort")
                .accessibilityValue(names[choice])
                .accessibilityAdjustableAction(step)
        }
    }
}

extension OnScreen.LanternWindowTests {
    @Test(.timeLimit(.minutes(2)), arguments: [1, 2, 3])
    func spokenTrialOfOneElement(way: Int) async throws {
        keepTheTestsGoing()
        NSApplication.shared.setActivationPolicy(.accessory)
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 400, height: 300), styleMask: [.titled],
            backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(
            rootView: OneElement(way: way).frame(width: 400, height: 300))
        NSApplication.shared.activate()
        window.makeKeyAndOrderFront(nil)
        window.layoutIfNeeded()
        defer { window.close() }
        func show(_ when: String) async {
            await Spoken.read(window).print(as: "trial \(way) \(when)")
            for element in Spoken.focused(in: window) {
                print("SPOKEN trial \(way) \(when) keyboard: \(element)")
            }
            fflush(stdout)
        }
        await show("at first")
        for name in ["Weave", "Sort"] {
            try press(window, "\t", code: 48)
            await show("after Tab to \(name)")
            for element in Spoken.now(window).named(name) {
                nonisolated(unsafe) let acted = element
                inOwnLoop(for: 0.3, named: "an action") {
                    if name == "Weave" { acted.press() } else { acted.increment() }
                }
            }
            await show("after the action of \(name)")
        }
    }
}
