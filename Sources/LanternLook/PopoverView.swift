import LanternKit
import SwiftUI

/// The popover as it is drawn, on its own ground: `docs/design/SPEC.md`, section 4. The lengths that the design has no
/// token for are those of its frames.
public struct PopoverView: View {
    private let content: PopoverContent
    private let stop: PopoverStop?
    private let press: (PopoverStop) -> Void
    @AccessibilityFocusState private var heard: Heard?

    /// What VoiceOver is at.
    private enum Heard: Hashable {
        case line
        case stop(PopoverStop)
    }

    /// With four rows.
    static let size = CGSize(width: Dimension.popoverWidth.points, height: 247)

    /// `stop` is the button that the keyboard is at.
    public init(
        _ content: PopoverContent, stop: PopoverStop? = nil,
        press: @escaping (PopoverStop) -> Void = { _ in }
    ) {
        self.content = content
        self.stop = stop
        self.press = press
    }

    public var body: some View {
        VStack(spacing: 0) {
            topLine
            VStack(spacing: Dimension.popoverRowGap.points) {
                ForEach(content.rows, id: \.view) { row in
                    let own = PopoverStop.row(row.view)
                    PopoverRowView(row: row, isFocused: stop == own) { press(own) }
                        .accessibilityFocused($heard, equals: .stop(own))
                }
            }
            footer
        }
        .padding([.horizontal, .top], Dimension.popoverPadding.points)
        .padding(.bottom, 6)
        .frame(width: Self.size.width)
        .foregroundStyle(Color(ColourToken.textPrimary))
        .background { ground }
        .accessibilityElement(children: .contain)
        .onAppear { heard = .line }
        .onChange(of: stop) { if let stop { heard = .stop(stop) } }
    }

    private var topLine: some View {
        HStack(spacing: Space.seven.points) {
            LanternSign(look: content.sign, hasGlow: true)
            Text(content.line)
                .font(.token(.line))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                // Read before the sign.
                .accessibilitySortPriority(1)
                .accessibilityFocused($heard, equals: .line)
        }
        .padding(.leading, 15)
        .frame(height: Dimension.popoverLine.points)
        .padding(.bottom, 2)
        .accessibilityElement(children: .contain)
    }

    private var footer: some View {
        HStack(spacing: Space.two.points) {
            HStack(spacing: 5) {
                if content.isOnBattery {
                    Image(systemName: "battery.50percent")
                        .font(.system(size: 8))
                        .frame(width: 13)
                        .accessibilityHidden(true)
                }
                if let readTime = content.readTime { Text(readTime).font(.token(.caption)) }
            }
            .foregroundStyle(Color(ColourToken.textSecondary))
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                press(.openLantern)
            } label: {
                Text("Open \(Lantern.name)")
                    .font(.token(.row))
                    .foregroundStyle(Color(ColourToken.accent))
                    .padding(.horizontal, Space.three.points)
                    .frame(height: 24)
                    .contentShape(Rectangle())
            }
            .modifier(FooterButton(isFocused: stop == .openLantern))
            .accessibilityFocused($heard, equals: .stop(.openLantern))
            Button {
                press(.settings)
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color(ColourToken.textSecondary))
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .modifier(FooterButton(isFocused: stop == .settings))
            .accessibilityLabel("Settings")
            .accessibilityFocused($heard, equals: .stop(.settings))
        }
        .lineLimit(1)
        .padding(.leading, Space.five.points)
        .padding([.top, .trailing], 5)
    }

    /// Where the popover is larger than this, as under its arrow, it has the colour of the top.
    private var ground: some View {
        LinearGradient(
            colors: [
                Color(GradientToken.groundPopover.top), Color(GradientToken.groundPopover.bottom),
            ], startPoint: .top, endPoint: .bottom
        )
        .background { Color(GradientToken.groundPopover.top).ignoresSafeArea() }
    }
}

/// A button of the system without a border.
private struct FooterButton: ViewModifier {
    let isFocused: Bool

    func body(content: Content) -> some View {
        content
            .buttonStyle(.borderless)
            .focusable(false)
            .focusRing(isFocused, radius: .radiusControl)
    }
}

/// The popover as it is open: it follows its model.
struct OpenPopoverView: View {
    let model: PopoverModel

    var body: some View {
        PopoverView(model.content, stop: model.stop) { model.press($0) }
    }
}
