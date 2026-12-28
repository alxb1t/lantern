import LanternKit
import SwiftUI

/// The lantern that tells how fresh the figures beside it are. Its light changes slowly.
struct LanternSign: View {
    let look: SignLook
    var side = SignDrawing.side
    /// In the popover only.
    var hasGlow = false
    @Environment(\.accessibilityReduceMotion) private var changesAtOnce

    var body: some View {
        let light = SignLight(look)
        ZStack {
            if hasGlow {
                part(SignDrawing.outerGlow, light.outerGlow, orHidden: .glowOuter)
                part(SignDrawing.innerGlow, light.innerGlow, orHidden: .glowOuter)
            }
            part(SignDrawing.glass, light.glass, orHidden: .lanternGlassDim)
            part(SignDrawing.flame, light.flame, orHidden: .lanternFlame)
            ForEach(SignDrawing.iron.indices, id: \.self) { place in
                part(SignDrawing.iron[place], .lanternIron, orHidden: .lanternIron)
            }
        }
        .frame(width: side, height: side)
        .animation(
            changesAtOnce ? nil : .easeInOut(duration: SignDrawing.changeSeconds), value: look
        )
        .accessibilityElement()
        .accessibilityLabel(look.label)
        .accessibilityAddTraits(.isImage)
    }

    /// A part without a colour is there and not seen, so that its light can come and go.
    private func part(
        _ part: DrawnPart, _ colour: ColourToken?, orHidden hidden: ColourToken
    ) -> some View {
        PartShape(part: part, scale: side / SignDrawing.side)
            .fill(Color(colour ?? hidden))
            .opacity(colour == nil ? 0 : 1)
    }
}
