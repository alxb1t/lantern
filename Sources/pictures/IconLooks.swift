import LanternKit
import LanternLook
import SwiftUI

/// The frame `icon-looks`: the looks of the menu bar icon, large and in their own size.
struct IconLooks: View {
    let isDark: Bool

    private let looks = [
        ("calm", MenuBarIcon(look: .calm)),
        ("busy", MenuBarIcon(look: .busy)),
        ("overloaded", MenuBarIcon(look: .overloaded)),
        ("calm, with the mark", MenuBarIcon(look: .calm, isMarked: true)),
        ("no data yet", MenuBarIcon(look: .noData)),
    ]

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ForEach(looks, id: \.0) { name, icon in
                VStack(spacing: 18) {
                    lantern(icon, side: 108)
                    lantern(icon, side: IconDrawing.side).frame(width: 72, height: 26)
                    Text(name).font(.token(.row)).frame(height: 18)
                }
                .frame(width: 128)
            }
        }
        .padding(.top, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .foregroundStyle(ink)
        .background(menuBar)
    }

    private func lantern(_ icon: MenuBarIcon, side: Double) -> some View {
        Image(nsImage: .lantern(icon, side: side)).renderingMode(.template)
    }

    // A menu bar as the frame has it, and what macOS draws in on it. They are no colours of the app.
    private var menuBar: Color {
        isDark
            ? Color(red: 27 / 255, green: 32 / 255, blue: 43 / 255)
            : Color(red: 227 / 255, green: 232 / 255, blue: 238 / 255)
    }
    private var ink: Color {
        isDark
            ? Color(red: 242 / 255, green: 243 / 255, blue: 245 / 255)
            : Color(red: 28 / 255, green: 30 / 255, blue: 34 / 255)
    }
}
