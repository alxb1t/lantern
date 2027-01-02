/// The keys that scroll a view from the keyboard.
enum ScrollStep: Sendable {
    case up, down, pageUp, pageDown
}

/// Where a view that scrolls up and down stands: how far it is scrolled, how high the part is that is seen, and how
/// high all of it is.
struct ScrollPlace: Equatable, Sendable {
    /// What Up and Down go by: three rows.
    static let line = 3 * Dimension.rowHeight.points

    var offset: Double = 0
    var seen: Double = 0
    var content: Double = 0

    /// What a bar that takes this much room takes of the view: all of it where the content is longer than what is seen,
    /// for only then does it show.
    func room(ofBar room: Double) -> Double { content > seen ? room : 0 }

    /// The room that is left at the right of the content: the padding there, less what a bar that shows has of it.
    /// What reaches further out of the content is cut off (plan 10, D17).
    func roomAtRight(ofBar room: Double) -> Double {
        max(Dimension.contentPaddingSide.points - self.room(ofBar: room), 0)
    }

    /// How far it is scrolled after this key, kept inside the content. A stack that builds only what is seen guesses
    /// the height: a guess that is already passed moves nothing the other way.
    func offset(after step: ScrollStep) -> Double {
        let by =
            switch step {
            case .up: -Self.line
            case .down: Self.line
            case .pageUp: -seen
            case .pageDown: seen
            }
        return min(max(offset + by, 0), max(content - seen, offset, 0))
    }
}
