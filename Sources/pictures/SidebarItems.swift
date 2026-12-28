import LanternKit
import LanternLook
import SwiftUI

/// The first two parts of the frame `component-controls`: an item of the sidebar in its states, and with those of its view.
struct SidebarItems: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Group {
                    SidebarItem(.view(.disk))
                    SidebarItem(.view(.disk), isHovered: true)
                    SidebarItem(.view(.disk), isPressed: true)
                    SidebarItem(.view(.disk), isSelected: true)
                    SidebarItem(.view(.disk), isFocused: true)
                    SidebarItem(.view(.disk)).disabled(true)
                }
                .frame(width: 104)
            }
            // As far apart as they are in the frame.
            .padding(.top, 52)
            .padding(.bottom, 69)
            HStack(spacing: 16) {
                ForEach([nil, Status.watch, .warn], id: \.self) { mark in
                    SidebarItem(.view(.health), mark: mark)
                        .frame(width: 156)
                        .background(
                            Color(ColourToken.groundSidebar), in: RoundedRectangle(cornerRadius: 7))
                }
            }
        }
        .padding(.leading, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(ColourToken.groundSkyBottom))
    }
}

/// Test 5 of the design: how the list of the system looks as a sidebar. It goes when that is known.
struct SystemList: View {
    @State private var chosen: Topic? = .load
    var body: some View {
        List(Topic.allCases, id: \.self, selection: $chosen) { view in
            HStack {
                Label(view.name, systemImage: "chart.bar")
                Spacer()
                Text("!")
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .background(Color(ColourToken.groundSidebar))
    }
}
