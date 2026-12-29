import SwiftUI

/// The frame `notifications`: the titles and the texts of the two, where the frame has them.
///
/// macOS draws a notification: its panel, the icon of the app, `now` and the shadow. None of that is Lantern's, so only
/// a plain panel stands behind the words, and the room of the icon stays empty. The desktop and the colours are those
/// of the frame, and no colours of the app.
struct Notifications: View {
    let isDark: Bool

    /// Those of the frame, with its figures. The hyphens of the name are the ones at which no line breaks.
    private let notices = [
        (
            "Overloaded for 5 minutes",
            "Load 18.9 on 10 cores. Heaviest: swiftpm\u{2011}testing\u{2011}helper, 112% CPU."
        ),
        ("Battery: service recommended", "Maximum capacity 78% of the design, after 251 cycles."),
    ]

    var body: some View {
        VStack(spacing: 16) {
            ForEach(notices, id: \.0) { title, text in
                panel(title, text)
            }
        }
        .padding(.top, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .foregroundStyle(colour(isDark ? 0xECEDEF : 0x1C1E22))
        .background(colour(isDark ? 0x080C15 : 0xC6CDD7))
    }

    /// 356 wide, with the words 60 from its left: the padding, the icon and the room beside it.
    private func panel(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .fontWeight(.semibold)
                .frame(height: 18)
            // Lines of 18, as those of the frame.
            Text(text)
                .lineSpacing(2)
                .padding(.vertical, 1)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 13).monospacedDigit())
        .frame(width: 282, alignment: .leading)
        .padding(EdgeInsets(top: 11, leading: 60, bottom: 12, trailing: 14))
        .background(colour(isDark ? 0x2B2F35 : 0xF4F5F7), in: RoundedRectangle(cornerRadius: 18))
    }

    private func colour(_ value: UInt32) -> Color {
        func part(_ shift: UInt32) -> Double { Double((value >> shift) & 0xFF) / 255 }
        return Color(.sRGB, red: part(16), green: part(8), blue: part(0))
    }
}
