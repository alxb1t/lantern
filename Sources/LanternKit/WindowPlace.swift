import Foundation

#if canImport(CoreGraphics)
    import CoreGraphics
#endif

/// What is remembered of the window from one start of the app to the next.
public struct WindowPlace: Codable, Equatable, Sendable {
    /// Its size and where it stood, in the points of all screens together, which count from the bottom. Nothing before
    /// it has been moved.
    public var frame: CGRect?
    public var view: Topic

    public init(frame: CGRect? = nil, view: Topic = .load) {
        self.frame = frame
        self.view = view
    }

    /// As much of its top has to be on a screen for the pointer to take hold of it.
    private static let hold = CGSize(width: 100, height: 24)

    /// Where it opens on these screens: where it was, and when it can not be taken hold of there, as after a screen is
    /// gone, wholly on the nearest one. Nothing when it has no place yet.
    public func frame(on screens: [CGRect], least: CGSize) -> CGRect? {
        guard var frame,
            [frame.minX, frame.minY, frame.width, frame.height].allSatisfy(\.isFinite)
        else { return nil }
        frame.size.width = max(frame.width, least.width)
        frame.size.height = max(frame.height, least.height)

        let top = CGRect(
            x: frame.minX, y: frame.maxY - Self.hold.height, width: frame.width,
            height: Self.hold.height)
        let isInReach = screens.contains { screen in
            let seen = screen.intersection(top)
            return seen.width >= Self.hold.width && seen.height >= Self.hold.height
        }
        if isInReach { return frame }

        func distance(_ screen: CGRect) -> Double {
            hypot(screen.midX - frame.midX, screen.midY - frame.midY)
        }
        guard let screen = screens.min(by: { distance($0) < distance($1) }) else { return nil }
        frame.size.width = min(frame.width, screen.width)
        frame.size.height = min(frame.height, screen.height)
        frame.origin.x = min(max(frame.minX, screen.minX), screen.maxX - frame.width)
        frame.origin.y = min(max(frame.minY, screen.minY), screen.maxY - frame.height)
        return frame
    }
}
