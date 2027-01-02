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
    /// What `10 months ago` takes in semibold, the widest age that stands out, and the least room that it leaves to the
    /// size before it. It stays whole and reaches out to the left of a column that is too narrow for it.
    static let oldAgeWidth = 86.0
    static let sizeGap = 6.0
    /// What `not on this Mac` reaches out to the left of the column of the size in the narrowest list, and a gap: so
    /// much sooner the path of its place ends.
    static let elsewhereRoom = 40.0
    /// A list narrower than this is narrow: there the narrower of the two age columns above holds the age and the gap
    /// no more.
    static let narrowList = (oldAgeWidth + sizeGap) / min(places[2], placesNotAllowed[2])
    /// Those of a narrow list. The age takes room from the name: the last column needs its own for `Read`.
    static let narrowedPlaces = [0.49, 0.14, 0.21, 0.16]
    /// Here the last column gives some too, where the button reaches into the empty age of its row.
    static let narrowedPlacesNotAllowed = [0.45, 0.14, 0.22, 0.19]

    static func places(hasNotAllowed: Bool, isScanning: Bool) -> [Double] {
        hasNotAllowed && !isScanning ? placesNotAllowed : places
    }

    /// Those of a narrow list.
    static func narrowPlaces(hasNotAllowed: Bool, isScanning: Bool) -> [Double] {
        hasNotAllowed && !isScanning ? narrowedPlacesNotAllowed : narrowedPlaces
    }

    /// Which of the two a list of this width takes. A list may have no others for a narrow one.
    static func shares(_ shares: [Double], narrow: [Double]?, in width: Double) -> [Double] {
        width < narrowList ? narrow ?? shares : shares
    }
}
