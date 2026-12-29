import SwiftUI

/// The small drawing of the lantern on its ground line: in the empty list of Disk and in the settings sheet.
struct GroundDrawingView: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(LanternDrawing.onGround.indices, id: \.self) { place in
                PartShape(part: LanternDrawing.onGround[place])
                    .fill(Color(ColourToken.drawingLine))
            }
        }
        .frame(width: LanternDrawing.groundSize.width, height: LanternDrawing.groundSize.height)
        .accessibilityHidden(true)
    }
}
