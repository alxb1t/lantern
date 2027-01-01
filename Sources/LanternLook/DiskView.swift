import AppKit
import LanternKit
import SwiftUI

/// The Disk view, under the header: the free space, what takes the rest, the known places and the dependency folders.
/// It scrolls under the header. `docs/design/SPEC.md`, section 5.3.
///
/// The known places are one stop of the keyboard, the switch of the sort the next, and the projects the last. In a list
/// Up and Down go from row to row, Left and Right between the two symbols of a place, and Return and Space press. Page Up
/// and Page Down scroll. The row with the keyboard is kept in sight, and so is what Tab comes to; Up at the first place
/// goes to the top. Where the projects or the switch go while the keyboard is there, it goes to the first of the known
/// places (plan 14, R10-9).
struct DiskView: View {
    let content: DiskContent
    let pointed: KnownPlace?
    let setPointed: (KnownPlace?) -> Void
    let take: (DiskStep) -> Void
    let openSettings: () -> Void
    /// The room that a scroll bar of this Mac takes when it shows.
    let barRoom: Double
    @FocusState private var focus: DiskPart?
    /// Where the keyboard is at the switch of the sort, whether its ring shows, and nothing where it is elsewhere. The
    /// switch has the keyboard for itself, and says so.
    @State private var sortRing: Bool?
    /// What the ring is to do, where the view moves the keyboard by itself.
    @State private var handedRing: Bool?
    /// The ring shows where the keyboard is, once it is used.
    @State private var isKeyboardUsed = false
    /// The row that the keyboard is at, and the symbol there.
    @State private var at: DiskStop?
    @State private var symbol = DiskSymbol.finder
    /// What VoiceOver is at. A list is one stop of the keyboard, so the arrows take VoiceOver along.
    @AccessibilityFocusState private var heard: DiskStop?
    @Environment(\.accessibilityReduceMotion) private var movesInSteps
    /// Where the view is scrolled to, and what of it is seen: Page Up and Page Down go by these.
    @State private var position = ScrollPosition(idType: String.self)
    @State private var extent = ScrollPlace()

    /// What the view can be scrolled to, beside the rows.
    private enum Mark: Hashable { case top, sortBy }

    var body: some View {
        ScrollViewReader { scroll in
            GeometryReader { outside in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        figure
                            .padding(.bottom, Space.five.points)
                        if let progress = content.progress {
                            line(progress)
                        }
                        if let panel = content.panel {
                            DiskPanel(panel: panel, pointed: pointed, point: point(over:_:))
                                .padding(.bottom, Space.seven.points)
                        }
                        DiskPlaces(
                            content: content, pointed: pointed, point: point(over:_:),
                            ringed: ringed(.places), symbol: symbol, heard: $heard, take: press
                        )
                        .part(.places, $focus) { key in used(key, in: .places, scroll) }
                        if let dependencies = content.dependencies {
                            DiskProjectsHeading(
                                dependencies: dependencies, take: take,
                                reached: { scroll.scrollTo(Mark.sortBy) },
                                isHeld: sortRing != nil, keyboard: { sortRing = $0 }
                            )
                            .id(Mark.sortBy)
                            DiskProjects(
                                dependencies: dependencies, ringed: ringed(.projects),
                                heard: $heard,
                                take: press, openSettings: openSettings
                            )
                            // It stays a stop while it has the keyboard, until that is handed on: macOS would
                            // take it first, and nobody would know where it was.
                            .part(
                                .projects, $focus,
                                isEnabled: content.has(.projects) || focus == .projects
                            ) { key in used(key, in: .projects, scroll) }
                        }
                    }
                    .viewPadding()
                    .asWide(as: outside.size.width)
                    .roomAtRight(extent, bar: barRoom)
                    .id(Mark.top)
                }
                .keyScrolled($position, $extent)
                .onChange(of: focus) {
                    guard let focus else { return }
                    if !stops(focus).contains(where: { $0 == at }) { at = stops(focus).first }
                    heard = at
                    // What was clicked is in sight, and the view stays where it is.
                    if let at, !NSApplication.shared.isAtAClick { scroll.scrollTo(at) }
                }
            }
        }
        .noteKeyboard(focus, in: $isKeyboardUsed, handed: $handedRing)
        .onChange(of: [content.has(.sortBy), content.has(.projects)]) { handOver() }
        .onChange(of: content.placeStops + content.projectStops) { old, new in
            at = new.kept(at, from: old)
        }
        // VoiceOver goes where the keyboard goes, also when the row that it was on is gone, as `Show 16 more` is.
        .onChange(of: at) { if let at, focus != nil { heard = at } }
    }

    /// What the keyboard was at has gone: it goes to the first of the known places, with the ring where one showed.
    private func handOver() {
        // The switch, or else the list that has the keyboard.
        let ring = sortRing
        let held: DiskPart? = ring != nil ? .sortBy : focus
        // With the whole heading gone, the switch is not there to say that it has lost the keyboard.
        if content.dependencies == nil { sortRing = nil }
        guard let next = content.handover(from: held) else { return }
        handedRing = ring ?? isKeyboardUsed
        at = content.placeStops.first
        focus = next
    }

    private func stops(_ part: DiskPart) -> [DiskStop] {
        part == .places ? content.placeStops : content.projectStops
    }

    private func ringed(_ part: DiskPart) -> DiskStop? {
        isKeyboardUsed && focus == part ? at : nil
    }

    private func point(over place: KnownPlace, _ isOver: Bool) {
        if isOver {
            setPointed(place)
        } else if pointed == place {
            setPointed(nil)
        }
    }

    /// A press of the pointer: the ring goes.
    private func press(_ step: DiskStep) {
        isKeyboardUsed = false
        take(step)
    }

    /// Says whether the key was for the list.
    private func used(_ key: KeyEquivalent, in part: DiskPart, _ scroll: ScrollViewProxy) -> Bool {
        let stops = stops(part)
        // The list may have the keyboard before it is told where.
        let here = stops.contains { $0 == at } ? at : stops.first
        // Above the first place stands the free space, which no row brings into sight.
        var goesToTop = false
        switch key {
        case .upArrow:
            goesToTop = part == .places && here == stops.first
            at = stops.stop(after: here, by: -1)
        case .downArrow: at = stops.stop(after: here, by: 1)
        case .leftArrow: symbol = .finder
        case .rightArrow: symbol = .copy
        case .pageUp, .pageDown:
            isKeyboardUsed = true
            return position.used(key, at: extent)
        case .return, .space:
            at = here
            if here == .settings {
                openSettings()
            } else if let here, let step = content.step(for: here, on: symbol) {
                take(step)
            }
        default: return false
        }
        isKeyboardUsed = true
        if goesToTop {
            scroll.scrollTo(Mark.top, anchor: .top)
        } else if let at {
            scroll.scrollTo(at)
        }
        return true
    }

    /// The one large number, or the word that there is none.
    private var figure: some View {
        Group {
            if let figure = content.figure {
                HStack(alignment: .firstTextBaseline, spacing: Space.five.points) {
                    Text(figure.number)
                        .font(.token(.figure))
                        .tracking(-0.5)
                    Text(figure.words)
                        .font(.token(.body))
                        .foregroundStyle(Color(ColourToken.textSecondary))
                }
                .accessibilityElement(children: .combine)
                // The line of SF Pro puts it so much lower than the frames have it, as in Load.
                .offset(y: -1.5)
            } else {
                Text(content.noFigure)
                    .font(.token(.title))
                    .foregroundStyle(Color(ColourToken.textSecondary))
            }
        }
        .lineLimit(1)
        .frame(height: TypeToken.figure.line)
    }

    /// The progress line, and under it what the grey sizes are.
    @ViewBuilder private func line(_ progress: Double) -> some View {
        GeometryReader { room in
            let shape = RoundedRectangle(cornerRadius: 2, style: .circular)
            ZStack(alignment: .leading) {
                shape.fill(Color(ColourToken.surfaceTrack))
                shape.fill(Color(ColourToken.accent))
                    .frame(width: room.size.width * progress)
            }
            .animation(
                movesInSteps
                    ? nil : .easeInOut(duration: MotionToken.progressLine.seconds),
                value: progress)
        }
        .frame(height: 3)
        .accessibilityElement()
        .accessibilityLabel("Scan")
        .accessibilityValue("\(Int(progress * 100)) percent")
        .padding(.bottom, content.greyNote == nil ? Space.six.points : 9)
        if let note = content.greyNote {
            Text(note)
                .font(.token(.row))
                .foregroundStyle(Color(ColourToken.textSecondary))
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: TypeToken.row.line)
                .padding(.bottom, Space.five.points)
        }
    }
}
