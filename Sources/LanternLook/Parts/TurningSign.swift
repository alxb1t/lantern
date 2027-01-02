import AppKit
import QuartzCore
import SwiftUI

/// The scan symbol, 12 points, which turns while its place is being read. Core Animation turns it, so it costs the app
/// nothing, and nothing is drawn when nobody sees the window. With *Reduce motion* on it stands still.
struct TurningSign: View {
    @Environment(\.accessibilityReduceMotion) private var standsStill

    var body: some View {
        Turning(turns: !standsStill)
            .frame(width: 12, height: 12)
            .accessibilityHidden(true)
    }
}

private struct Turning: NSViewRepresentable {
    let turns: Bool

    func makeNSView(context: Context) -> TurningView {
        let view = TurningView()
        view.image = NSImage(
            systemSymbolName: "arrow.triangle.2.circlepath", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 10, weight: .semibold))
        view.imageScaling = .scaleProportionallyDown
        view.contentTintColor = .token(.accent)
        view.setAccessibilityElement(false)
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ view: TurningView, context: Context) {
        view.turns = turns
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: TurningView, context: Context)
        -> CGSize?
    {
        CGSize(width: 12, height: 12)
    }
}

private final class TurningView: NSImageView {
    private static let key = "turn"
    /// The size for which the turn was made.
    private var turned = CGSize.zero

    var turns = false {
        didSet { if turns != oldValue { turn() } }
    }

    override func layout() {
        super.layout()
        if turned != bounds.size { turn() }
    }

    /// A layer loses its animations when its view leaves the window.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        turn()
    }

    /// Round the middle of the view, wherever AppKit has put the point that the layer turns about.
    private func turn() {
        guard let layer else { return }
        layer.removeAnimation(forKey: Self.key)
        turned = bounds.size
        guard turns, window != nil, !bounds.isEmpty else { return }
        let x = (0.5 - layer.anchorPoint.x) * bounds.width
        let y = (0.5 - layer.anchorPoint.y) * bounds.height
        let steps = 36
        let animation = CAKeyframeAnimation(keyPath: "transform")
        animation.values = (0...steps).map { step in
            // Clockwise on the screen is towards a smaller angle: y grows upwards here.
            let angle = -2 * Double.pi * Double(step) / Double(steps)
            let there = CATransform3DMakeTranslation(x, y, 0)
            let round = CATransform3DRotate(there, angle, 0, 0, 1)
            return NSValue(caTransform3D: CATransform3DTranslate(round, -x, -y, 0))
        }
        animation.duration = MotionToken.scanSymbol.seconds
        animation.repeatCount = .infinity
        animation.isRemovedOnCompletion = false
        layer.add(animation, forKey: Self.key)
    }
}
