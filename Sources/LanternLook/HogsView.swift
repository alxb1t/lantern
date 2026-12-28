import AppKit
import LanternKit
import SwiftUI

/// The Hogs view, under the header. `docs/design/SPEC.md`, section 5.2.
///
/// Each of its lists is one stop of the keyboard, after the switches. In the processes Up, Down, Page Up and Page Down
/// scroll; in the services the arrows go from row to row.
struct HogsView: View {
    let content: HogsContent
    let take: (HogsStep) -> Void

    var body: some View {
        switch content.list {
        case .processes: Processes(list: content.processes)
        case .services: ServicesView(services: content.services, take: take)
        }
    }
}

/// The processes that used the most CPU time. It scrolls under the header.
private struct Processes: View {
    /// Nothing before the first answer of the record.
    let list: HogsContent.Processes?
    @FocusState private var focus: Part?
    /// The ring shows where the keyboard is, once it is used.
    @State private var isKeyboardUsed = false
    /// Where the view is scrolled to, and what of it is seen.
    @State private var scroll = ScrollPosition(idType: String.self)
    @State private var place = ScrollPlace()

    private enum Part: Hashable { case list }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let list {
                    HogList(list: list)
                } else {
                    Color.clear.frame(height: 1)
                }
            }
            .padding(.horizontal, Dimension.contentPaddingSide.points)
            .padding(.bottom, Dimension.contentPaddingBottom.points)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollPosition($scroll)
        .onScrollGeometryChange(for: ScrollPlace.self) { geometry in
            ScrollPlace(
                offset: geometry.contentOffset.y, seen: geometry.containerSize.height,
                content: geometry.contentSize.height)
        } action: { _, new in
            place = new
        }
        // Inside the edges, where the whole list is the stop.
        .overlay {
            if isKeyboardUsed, focus == .list {
                RoundedRectangle(cornerRadius: Dimension.radiusControl.points, style: .circular)
                    .strokeBorder(
                        Color(ColourToken.accent), lineWidth: Dimension.focusRingWidth.points
                    )
                    .padding(Space.three.points)
                    .allowsHitTesting(false)
            }
        }
        .part(.list, $focus) { key in
            switch key {
            case .upArrow: scrollTo(.up)
            case .downArrow: scrollTo(.down)
            case .pageUp: scrollTo(.pageUp)
            case .pageDown: scrollTo(.pageDown)
            default: return false
            }
            isKeyboardUsed = true
            return true
        }
        .onChange(of: focus) {
            isKeyboardUsed = NSApplication.shared.currentEvent?.type == .keyDown
        }
    }

    private func scrollTo(_ step: ScrollStep) {
        scroll.scrollTo(y: place.offset(after: step))
    }
}
