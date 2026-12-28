import LanternKit
import LanternLook
import SwiftUI

/// The frame `component-controls`: an item of the sidebar in its states and with those of its view, the controls, and
/// the marks of a state. A press, the pointer and the keyboard cannot be forced on a control of the system, so of
/// those only rest and disabled are here; in a picture its tint is grey.
struct ComponentControls: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading("View switch, a sidebar item", isFirst: true)
            HStack(alignment: .top, spacing: 10) {
                item("rest", SidebarItem(.view(.disk)))
                item("hover", SidebarItem(.view(.disk), isHovered: true))
                item("pressed", SidebarItem(.view(.disk), isPressed: true))
                item("selected", SidebarItem(.view(.disk), isSelected: true))
                item("focused", SidebarItem(.view(.disk), isFocused: true))
                item("disabled", SidebarItem(.view(.disk)).disabled(true))
            }
            heading("View switch, with the state of its view")
            HStack(spacing: 16) {
                ForEach([nil, Status.watch, .warn], id: \.self) { mark in
                    state(
                        mark.map { "\($0)" } ?? "ok: no mark",
                        SidebarItem(.view(.health), mark: mark)
                            .frame(width: 156)
                            .background(
                                Color(ColourToken.groundSidebar),
                                in: RoundedRectangle(cornerRadius: 7)))
                }
            }
            heading("List switch")
            HStack(spacing: 12) {
                state("rest", listSwitch)
                state("disabled", listSwitch.disabled(true))
            }
            heading("Button")
            HStack(spacing: 20) {
                state("rest", PushButton("Rescan", symbol: "arrow.clockwise"))
                state("disabled", PushButton("Rescan", symbol: "arrow.clockwise").disabled(true))
                state("borderless", LinkButton("Show 23 more"))
                state("symbol", SymbolButton(.settings))
            }
            heading("Prominent button: Done in the settings sheet")
            HStack(spacing: 20) {
                state("rest", ProminentButton("Done"))
                state("disabled", ProminentButton("Done").disabled(true))
            }
            heading("Switch")
            HStack(spacing: 32) {
                state("on", OnOffSwitch("on", isOn: .constant(true)))
                state("off", OnOffSwitch("off", isOn: .constant(false)))
                state("disabled", OnOffSwitch("disabled", isOn: .constant(true)).disabled(true))
            }
            heading("State mark, 12 pt, always with its word or in a labelled place")
            HStack(spacing: 32) {
                word("ok", .textSecondary)
                HStack(spacing: 4) {
                    StateMark(status: .watch)
                    word("watch", .stateWatch).fontWeight(.semibold)
                }
                HStack(spacing: 4) {
                    StateMark(status: .warn)
                    word("warn", .stateWarn).fontWeight(.semibold)
                }
                HStack(spacing: 4) {
                    Image(systemName: "lock").font(.system(size: 11))
                    word("not allowed", .textSecondary)
                }
                word("not available", .textSecondary)
            }
            .foregroundStyle(Color(ColourToken.textSecondary))
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .foregroundStyle(Color(ColourToken.textPrimary))
        .background(Color(ColourToken.groundSkyBottom))
    }

    private var listSwitch: some View {
        SegmentedSwitch(
            "List", choices: ["Processes", "Services"], selection: .constant("Processes"),
            name: { $0 })
    }

    private func heading(_ words: String, isFirst: Bool = false) -> some View {
        Text(words)
            .font(.token(.body))
            .fontWeight(.semibold)
            .padding(.top, isFirst ? 0 : 22)
            .padding(.bottom, 10)
    }

    private func item(_ name: String, _ view: some View) -> some View {
        state(name, view.frame(width: 104))
    }

    /// Something with the name of its state under it.
    private func state(_ name: String, _ view: some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            view.frame(minHeight: 26)
            word(name, .textSecondary)
        }
    }

    private func word(_ words: String, _ colour: ColourToken) -> Text {
        Text(words).font(.token(.caption)).foregroundStyle(Color(colour))
    }
}
