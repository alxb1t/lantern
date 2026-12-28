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
    func focusRing(_ isShown: Bool, radius: Dimension) -> some View {
        let width = Dimension.focusRingWidth.points
        // To the middle of the line.
        let distance = Dimension.focusRingOffset.points + width / 2
        return overlay {
            if isShown {
                RoundedRectangle(cornerRadius: radius.points + distance, style: .circular)
                    .stroke(Color(ColourToken.accent), lineWidth: width)
                    .padding(-distance)
            }
        }
    }
}
