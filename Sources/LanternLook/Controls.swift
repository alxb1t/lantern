import AppKit
import SwiftUI

// The controls of the design: `docs/design/SPEC.md`, section 10, *Controls*. All are the system's, and none is drawn
// by hand. Their sizes are the system's too: who has little room sets `controlSize`.

/// The system's push button, with a symbol where the frame shows one. It takes no tint.
public struct PushButton: View {
    private let title: String
    private let symbol: String?
    private let press: () -> Void

    public init(_ title: String, symbol: String? = nil, press: @escaping () -> Void = {}) {
        self.title = title
        self.symbol = symbol
        self.press = press
    }

    public var body: some View {
        Button(action: press) {
            HStack(spacing: 5) {
                if let symbol { Image(systemName: symbol).accessibilityHidden(true) }
                Text(title)
            }
        }
        .buttonStyle(.bordered)
    }
}

/// The system's prominent button.
public struct ProminentButton: View {
    private let title: String
    private let press: () -> Void

    public init(_ title: String, press: @escaping () -> Void = {}) {
        self.title = title
        self.press = press
    }

    public var body: some View {
        Button(title, action: press)
            .buttonStyle(.borderedProminent)
            .tint(Color(ControlLook.tint))
    }
}

/// The system's switch. It shows no words: `label` is that of its row, for VoiceOver.
public struct OnOffSwitch: View {
    private let label: String
    private let isOn: Binding<Bool>

    public init(_ label: String, isOn: Binding<Bool>) {
        self.label = label
        self.isOn = isOn
    }

    public var body: some View {
        Toggle(label, isOn: isOn)
            .toggleStyle(.switch)
            .labelsHidden()
            .tint(Color(ControlLook.tint))
    }
}

// A switch or a segmented control that the keyboard stops at is one element for VoiceOver (plan 14, R10-3): the
// control is hidden from it, and the stop behind it says what the control says and does what its keys do. So VoiceOver's
// place is there when the keyboard is.

extension View {
    /// The element of a switch, on its stop. `press` does what Space does. A switch that is turned off is found all
    /// the same, dimmed, and a press does nothing there.
    func spokenSwitch(
        _ label: String, isOn: Bool, isEnabled: Bool, press: @escaping () -> Void
    ) -> some View {
        accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityValue(isOn ? "on" : "off")
            .accessibilityAddTraits(.isToggle)
            .accessibilityAction { if isEnabled { press() } }
            .disabled(!isEnabled)
    }

    /// The element of a segmented control, on its stop: `value` is the name of the choice, and `step` goes so many
    /// places on, as Right does with 1 and Left with -1.
    func spokenSegments(_ label: String, value: String, step: @escaping (Int) -> Void)
        -> some View
    {
        accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityValue(value)
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: step(1)
                case .decrement: step(-1)
                @unknown default: break
                }
            }
    }
}

/// The system's segmented control, as the list switch, the period switch and the sort switch are. SwiftUI gives no way
/// to colour it on macOS. `label` says to VoiceOver what is chosen there. It does not take the keyboard itself: who
/// wants it as a stop makes it one, as for a push button.
public struct SegmentedSwitch<Choice: Hashable>: View {
    private let label: String
    private let choices: [Choice]
    private let selection: Binding<Choice>
    private let name: (Choice) -> String

    public init(
        _ label: String, choices: [Choice], selection: Binding<Choice>,
        name: @escaping (Choice) -> String
    ) {
        self.label = label
        self.choices = choices
        self.selection = selection
        self.name = name
    }

    public var body: some View {
        Segments(
            label: label, names: choices.map(name),
            chosen: choices.firstIndex(of: selection.wrappedValue)
        ) { place in
            selection.wrappedValue = choices[place]
        }
        .fixedSize()
    }
}

/// The segmented control of AppKit. That of SwiftUI takes no click that also brings its window to the front.
private struct Segments: NSViewRepresentable {
    let label: String
    let names: [String]
    let chosen: Int?
    let choose: (Int) -> Void

    func makeNSView(context: Context) -> SegmentsControl {
        let control = SegmentsControl()
        control.trackingMode = .selectOne
        control.target = control
        control.action = #selector(SegmentsControl.pressed)
        return control
    }

    func updateNSView(_ control: SegmentsControl, context: Context) {
        control.setAccessibilityLabel(label)
        control.segmentCount = names.count
        for (place, name) in names.enumerated() { control.setLabel(name, forSegment: place) }
        control.selectedSegment = chosen ?? -1
        control.isEnabled = context.environment.isEnabled
        control.controlSize =
            switch context.environment.controlSize {
            case .mini: .mini
            case .small: .small
            case .large, .extraLarge: .large
            default: .regular
            }
        control.choose = choose
        control.invalidateIntrinsicContentSize()
    }

    func sizeThatFits(
        _ proposal: ProposedViewSize, nsView control: SegmentsControl, context: Context
    ) -> CGSize? {
        control.intrinsicContentSize
    }
}

/// It also takes the click that brings its window to the front.
final class SegmentsControl: NSSegmentedControl {
    var choose: (Int) -> Void = { _ in }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    /// The keyboard is that of the stop around it, also where macOS is set to give it to controls.
    override var acceptsFirstResponder: Bool { false }
    override var canBecomeKeyView: Bool { false }

    @objc func pressed() {
        if selectedSegment >= 0 { choose(selectedSegment) }
    }
}

/// A button without a border that is words, such as *Show 23 more*.
public struct LinkButton: View {
    private let title: String
    private let press: () -> Void

    public init(_ title: String, press: @escaping () -> Void = {}) {
        self.title = title
        self.press = press
    }

    public var body: some View {
        Button(action: press) {
            Text(title)
                .font(.token(.row))
                .foregroundStyle(Color(ControlLook.link))
                .padding(.horizontal, Space.three.points)
                .frame(height: ControlLook.symbolSide)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
    }
}

/// A button without a border that is one symbol.
public struct SymbolButton: View {
    private let action: SymbolAction
    private let press: () -> Void
    @Environment(\.isInPointedRow) private var isInPointedRow

    public init(_ action: SymbolAction, press: @escaping () -> Void = {}) {
        self.action = action
        self.press = press
    }

    public var body: some View {
        Button(action: press) {
            Image(systemName: action.symbol)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color(ControlLook.symbol(inPointedRow: isInPointedRow)))
                .frame(width: ControlLook.symbolSide, height: ControlLook.symbolSide)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(action.label)
    }
}

private struct InPointedRow: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Set by a row on what stands in its slot, while the pointer is over the row.
    var isInPointedRow: Bool {
        get { self[InPointedRow.self] }
        set { self[InPointedRow.self] = newValue }
    }
}
