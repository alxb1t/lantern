import Foundation

/// Where the two bars of the disk stand, at any width: `docs/design/SPEC.md`, section 10, *Disk bar*, and the frames.
/// The upper bar is the whole disk, and the lower one the known places, made larger.
enum DiskBarDrawing {
    static let upperHeight = 18.0
    /// Its outline is rounded a point more than the parts below.
    static let upperRadius = 5.0
    static let lowerHeight = 24.0
    static let gap = 2.0
    static let radius = 4.0
    /// Where the name of a part begins.
    static let nameInset = 7.0
    /// The room between the two bars, in which the lines stand.
    static let connectorHeight = 14.0

    /// How wide each of the two filled stretches of the upper bar is.
    static func upper(knownShare: Double, otherShare: Double, width: Double) -> (
        known: Double, other: Double
    ) {
        (knownShare * width, otherShare * width)
    }

    /// How wide each part of the lower bar is: they share what the gaps leave, by their bytes.
    static func parts(_ bytes: [Int], width: Double) -> [Double] {
        let room = max(0, width - gap * Double(max(bytes.count - 1, 0)))
        let all = Double(max(bytes.reduce(0, +), 1))
        return bytes.map { room * Double($0) / all }
    }

    /// The two lines from the known places of the upper bar to the ends of the lower one.
    static func connector(knownWidth: Double, width: Double) -> DrawnPart {
        DrawnPart(
            .outline([
                .move(CGPoint(0.5, 1)), .line(CGPoint(0.5, connectorHeight - 1)),
                .move(CGPoint(knownWidth, 1)),
                .line(CGPoint(width - 0.5, connectorHeight - 1)),
            ]), .line(width: 1, hasRoundEnds: false))
    }
}

/// The widths of the columns of the two lists, as shares of the width of the list.
enum DiskColumns {
    static let places = [0.52, 0.14, 0.18, 0.16]
    /// While a place is not allowed and no scan runs: there the button needs room.
    static let placesNotAllowed = [0.45, 0.12, 0.17, 0.26]
    static let projects = [0.40, 0.14, 0.18, 0.28]
    /// In a list narrower than this, as in the smallest window, the columns of `placesNotAllowed` are too narrow for
    /// `not allowed` and for the age of an old place beside its size. The last column gives them room, where the button
    /// reaches into the empty age of its row.
    static let narrowList = 500.0
    static let placesNotAllowedNarrow = [0.45, 0.14, 0.22, 0.19]

    static func places(hasNotAllowed: Bool, isScanning: Bool) -> [Double] {
        hasNotAllowed && !isScanning ? placesNotAllowed : places
    }

    /// Those of a narrow list, where they are others.
    static func narrowPlaces(hasNotAllowed: Bool, isScanning: Bool) -> [Double]? {
        hasNotAllowed && !isScanning ? placesNotAllowedNarrow : nil
    }
}
