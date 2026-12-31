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
    public init(
        _ content: WindowContent, view: Topic, load: LoadContent? = nil, hogs: HogsContent? = nil,
        disk: DiskContent? = nil, pointed: KnownPlace? = nil, health: HealthContent? = nil,
        barRoom: Double = 0
    ) {
        let model = WindowModel(content, view: view)
        model.load = load
        model.hogs = hogs
        model.disk = disk
        model.pointed = pointed
        model.health = health
        model.barRoom = barRoom
        self.init(model)
    }

    public var body: some View {
        HStack(spacing: 0) {
            // Each of the three is a section of its own, so that Tab goes through the sidebar, then the header, then the view:
            // without them it went by the rows of the window, from the sidebar into the view and only then to the header.
            Sidebar(model)
                .focusSection()
            VStack(spacing: 0) {
                header
                    .focusSection()
                ViewContent(model: model)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .focusSection()
            }
            .background {
                LinearGradient(.groundSky)
            }
        }
        .foregroundStyle(Color(ColourToken.textPrimary))
        // It asks for no less than the smallest window has (plan 10, D14). With room enough this changes nothing.
        .frame(minWidth: MainWindow.least.width, minHeight: MainWindow.least.height)
    }

    private var header: some View {
        HStack(spacing: 14) {
            Text(model.view.name)
                .font(.token(.title))
                .accessibilityAddTraits(.isHeader)
                // It leaves a drag to the area behind it, and so does the sign.
                .allowsHitTesting(false)
            ViewHeaderLeft(model: model)
            Spacer(minLength: 0)
            HStack(spacing: Space.three.points) {
                LanternSign(look: model.content.sign, side: SignDrawing.sideInWindow)
                    .allowsHitTesting(false)
                ViewHeaderRight(model: model)
            }
        }
        .lineLimit(1)
        .padding(.horizontal, Dimension.contentPaddingSide.points)
        .frame(height: Dimension.headerHeight.points)
        .background { DragArea() }
        .accessibilityElement(children: .contain)
    }
}
