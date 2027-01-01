import LanternKit
import SwiftUI

/// The Hogs view, under the header. `docs/design/SPEC.md`, section 5.2.
///
/// Each of its lists is one stop of the keyboard, after the switches. In the processes Up, Down, Page Up and Page Down
/// scroll; in the services Up and Down go from row to row, and Page Up and Page Down scroll.
struct HogsView: View {
    let content: HogsContent
    let take: (HogsStep) -> Void
    /// The room that a scroll bar of this Mac takes when it shows.
    let barRoom: Double

    var body: some View {
        switch content.list {
        case .processes: Processes(list: content.processes, barRoom: barRoom)
        case .services:
            ServicesView(services: content.services, take: take, barRoom: barRoom)
        }
    }
}

/// The processes that used the most CPU time. It scrolls under the header.
private struct Processes: View {
    /// Nothing before the first answer of the record.
    let list: HogsContent.Processes?
    let barRoom: Double
    @FocusState private var focus: Part?
    /// The ring shows where the keyboard is, once it is used.
    @State private var isKeyboardUsed = false
    /// Where the view is scrolled to, and what of it is seen.
    @State private var scroll = ScrollPosition(idType: String.self)
    @State private var place = ScrollPlace()

    private enum Part: Hashable { case list }

    var body: some View {
        GeometryReader { outside in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if let list {
                        HogList(list: list)
                    } else {
                        Color.clear.frame(height: 1)
                    }
                }
                .viewPadding()
                .asWide(as: outside.size.width)
            }
            .keyScrolled($scroll, $place)
            // Inside the edges, where the whole list is the stop.
            .overlay {
                if isKeyboardUsed, focus == .list {
                    RoundedRectangle(cornerRadius: Dimension.radiusControl.points, style: .circular)
                        .strokeBorder(
                            Color(ColourToken.accent), lineWidth: Dimension.focusRingWidth.points
                        )
                        .padding(Space.three.points)
                        // Left of a bar that takes room (plan 10, D17).
                        .padding(.trailing, place.room(ofBar: barRoom))
                        .allowsHitTesting(false)
                }
            }
            .part(.list, $focus) { key in
                guard scroll.used(key, at: place) else { return false }
                isKeyboardUsed = true
                return true
            }
        }
        .noteKeyboard(focus, in: $isKeyboardUsed)
    }
}
