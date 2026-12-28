import LanternKit
import SwiftUI

/// An item of the sidebar as it is drawn, in any of its states.
public struct SidebarItem: View {
    private let place: SidebarPlace
    private let mark: Status?
    private let look: SidebarItemLook
    private let isFocused: Bool
    @Environment(\.isEnabled) private var isEnabled

    /// It is focused when the keyboard is at it.
    public init(
        _ place: SidebarPlace, mark: Status? = nil, isSelected: Bool = false,
        isHovered: Bool = false, isPressed: Bool = false, isFocused: Bool = false
    ) {
        self.place = place
        self.mark = mark
        self.isFocused = isFocused
        look = SidebarItemLook(
            place, isSelected: isSelected, isHovered: isHovered, isPressed: isPressed)
    }

    public var body: some View {
        HStack(spacing: Space.four.points) {
            Image(systemName: place.symbol)
                .font(.system(size: 12, weight: look.isBold ? .semibold : .medium))
                .foregroundStyle(Color(look.symbol))
                .frame(width: 15, height: 15)
                .accessibilityHidden(true)
            Text(place.name)
                .font(.token(.body))
                .fontWeight(look.isBold ? .semibold : .regular)
                .foregroundStyle(Color(look.text))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let mark { StateMark(status: mark).accessibilityHidden(true) }
        }
        .padding(.horizontal, Space.four.points)
        .frame(height: Dimension.sidebarItem.points)
        .background {
            if let fill = look.fill {
                RoundedRectangle(cornerRadius: Dimension.radiusItem.points, style: .circular)
                    .fill(Color(fill))
            }
        }
        .opacity(isEnabled ? 1 : SidebarItemLook.disabledOpacity)
        .focusRing(isFocused, radius: .radiusItem)
        .contentShape(Rectangle())
    }
}

/// An item that can be pressed.
struct SidebarButton: View {
    private let place: SidebarPlace
    private let mark: Status?
    private let isSelected: Bool
    private let isFocused: Bool
    private let press: () -> Void
    @State private var isHovered = false

    init(
        _ place: SidebarPlace, mark: Status? = nil, isSelected: Bool = false, isFocused: Bool,
        press: @escaping () -> Void
    ) {
        self.place = place
        self.mark = mark
        self.isSelected = isSelected
        self.isFocused = isFocused
        self.press = press
    }

    var body: some View {
        Button(place.name, action: press)
            .buttonStyle(ItemStyle(item: self, isHovered: isHovered))
            // The sidebar takes the keyboard as a whole.
            .focusable(false)
            .onHover { isHovered = $0 }
            // The ring lies over the items beside it.
            .zIndex(isFocused ? 1 : 0)
    }

    private struct ItemStyle: ButtonStyle {
        let item: SidebarButton
        let isHovered: Bool

        func makeBody(configuration: Configuration) -> some View {
            SidebarItem(
                item.place, mark: item.mark, isSelected: item.isSelected, isHovered: isHovered,
                isPressed: configuration.isPressed, isFocused: item.isFocused)
        }
    }
}
