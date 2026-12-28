import LanternKit
import SwiftUI

/// The window as it is drawn, but for its three buttons: the sidebar, and beside it the header of the view that is chosen
/// over its content. `docs/design/SPEC.md`, section 5.
public struct WindowView: View {
    private let model: WindowModel

    init(_ model: WindowModel) {
        self.model = model
    }

    /// The window as it stands at one moment.
    public init(_ content: WindowContent, view: Topic) {
        self.init(WindowModel(content, view: view))
    }

    public var body: some View {
        HStack(spacing: 0) {
            Sidebar(model)
            VStack(spacing: 0) {
                header
                ViewContent(view: model.view)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(.horizontal, Dimension.contentPaddingSide.points)
                    .padding(.bottom, Dimension.contentPaddingBottom.points)
            }
            .background {
                LinearGradient(
                    colors: [
                        Color(GradientToken.groundSky.top), Color(GradientToken.groundSky.bottom),
                    ], startPoint: .top, endPoint: .bottom)
            }
        }
        .foregroundStyle(Color(ColourToken.textPrimary))
    }

    private var header: some View {
        HStack(spacing: 14) {
            Text(model.view.name)
                .font(.token(.title))
                .accessibilityAddTraits(.isHeader)
                // It leaves a drag to the area behind it, and so does the sign.
                .allowsHitTesting(false)
            ViewHeaderLeft(view: model.view)
            Spacer(minLength: 0)
            HStack(spacing: Space.three.points) {
                LanternSign(look: model.content.sign, side: SignDrawing.sideInWindow)
                    .allowsHitTesting(false)
                ViewHeaderRight(view: model.view, readTime: model.content.readTime)
            }
        }
        .lineLimit(1)
        .padding(.horizontal, Dimension.contentPaddingSide.points)
        .frame(height: Dimension.headerHeight.points)
        .background { DragArea() }
        .accessibilityElement(children: .contain)
    }
}
