import SwiftUI

/// A view that scrolls under the header and is one stop of the keyboard: there Up, Down, Page Up and Page Down scroll
/// it, and a ring shows where the keyboard is. The ring stands inside the edges of the view.
struct ScrollingStop<Content: View>: View {
    /// The room that a scroll bar of this Mac takes when it shows.
    let barRoom: Double
    /// How far inside the head the ring begins: at the sides and at the foot it is always `Space.three`.
    var ringAtHead = Space.three.points
    /// What is scrolled, from the top down.
    @ViewBuilder let content: Content
    @FocusState private var focus: Part?
    /// The ring shows where the keyboard is, once it is used.
    @State private var isKeyboardUsed = false
    /// Where the view is scrolled to, and what of it is seen.
    @State private var scroll = ScrollPosition(idType: String.self)
    @State private var place = ScrollPlace()

    private enum Part: Hashable { case whole }

    private var isRinged: Bool { isKeyboardUsed && focus == .whole }

    var body: some View {
        GeometryReader { outside in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    content
                }
                .viewPadding()
                .asWide(as: outside.size.width)
            }
            .keyScrolled($scroll, $place)
            .innerRing(
                isRinged,
                insets: EdgeInsets(
                    top: ringAtHead, leading: Space.three.points, bottom: Space.three.points,
                    // Left of a bar that takes room (plan 10, D17). Without a ring the place is not read, so that a
                    // scroll lays nothing out anew.
                    trailing: Space.three.points + (isRinged ? place.room(ofBar: barRoom) : 0)),
                takesPointer: false
            )
            .part(.whole, $focus) { key in
                guard scroll.used(key, at: place) else { return false }
                isKeyboardUsed = true
                return true
            }
        }
        .noteKeyboard(focus, in: $isKeyboardUsed)
    }
}
