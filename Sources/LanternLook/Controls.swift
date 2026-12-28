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

/// The system's segmented control, as the list switch, the period switch and the sort switch are. SwiftUI gives no way
/// to colour it on macOS. `label` says to VoiceOver what is chosen there.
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
        Picker(label, selection: selection) {
            ForEach(choices, id: \.self) { Text(name($0)).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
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
