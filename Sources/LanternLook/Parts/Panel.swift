import LanternKit
import SwiftUI

extension View {
    /// Puts this on a panel, which shows the state of what is on it at its edge.
    func panel(
        _ kind: PanelKind, status: Status? = nil, isHovered: Bool = false, isPressed: Bool = false
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: Dimension.radiusPanel.points, style: .circular)
        return background {
            shape.fill(Color(kind.fill(isHovered: isHovered, isPressed: isPressed)))
            shape.strokeBorder(Color(kind.edge(status)), lineWidth: 1)
        }
    }

    /// The ring round a button that the keyboard is at. The radius is that of the button.
    /// `room` is what is left for it at the right, where that is less than it takes: it then comes closer there.
    func focusRing(_ isShown: Bool, radius: Dimension, room: Double = .infinity) -> some View {
        let width = Dimension.focusRingWidth.points
        // To the middle of the line.
        let distance = Dimension.focusRingOffset.points + width / 2
        let atRight = min(distance, room - width / 2)
        return overlay {
            if isShown {
                RoundedRectangle(cornerRadius: radius.points + distance, style: .circular)
                    .stroke(Color(ColourToken.accent), lineWidth: width)
                    .padding(
                        EdgeInsets(
                            top: -distance, leading: -distance, bottom: -distance,
                            trailing: -atRight))
            }
        }
    }
}

extension View {
    /// The ring just inside the edges of what the keyboard is at, or so far further in as `insets` say. Where it is not
    /// to take the pointer, a click goes to what is under it.
    func innerRing(
        _ isShown: Bool, insets: EdgeInsets = EdgeInsets(), takesPointer: Bool = true
    ) -> some View {
        overlay {
            if isShown {
                RoundedRectangle(cornerRadius: Dimension.radiusControl.points, style: .circular)
                    .strokeBorder(
                        Color(ColourToken.accent), lineWidth: Dimension.focusRingWidth.points
                    )
                    .padding(insets)
                    .allowsHitTesting(takesPointer)
            }
        }
    }
}

extension View {
    /// The ring of what stands at the right edge of a view that scrolls: beside a bar that takes room it stays whole.
    func focusRingAtEdge(_ isShown: Bool, radius: Dimension) -> some View {
        modifier(RingAtEdge(isShown: isShown, radius: radius))
    }
}

private struct RingAtEdge: ViewModifier {
    let isShown: Bool
    let radius: Dimension
    @Environment(\.roomAtRight) private var room

    func body(content: Content) -> some View {
        content.focusRing(isShown, radius: radius, room: room)
    }
}
