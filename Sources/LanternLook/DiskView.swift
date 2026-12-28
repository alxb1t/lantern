import LanternKit
import SwiftUI

/// The Disk view, under the header: the free space, what takes the rest, the known places and the dependency folders.
/// It scrolls under the header. `docs/design/SPEC.md`, section 5.3.
///
/// The known places are one stop of the keyboard, the switch of the sort the next, and the projects the last. In a list
/// Up and Down go from row to row, Left and Right between the two symbols of a place, and Return and Space press.
struct DiskView: View {
    let content: DiskContent
    let pointed: KnownPlace?
    let setPointed: (KnownPlace?) -> Void
    let take: (DiskStep) -> Void
    let openSettings: () -> Void
    @FocusState private var focus: Part?
    /// The ring shows where the keyboard is, once it is used.
    @State private var isKeyboardUsed = false
    /// The row that the keyboard is at, and the symbol there.
    @State private var at: DiskStop?
    @State private var symbol = DiskSymbol.finder
    /// What VoiceOver is at. A list is one stop of the keyboard, so the arrows take VoiceOver along.
    @AccessibilityFocusState private var heard: DiskStop?
    @Environment(\.accessibilityReduceMotion) private var movesInSteps

    private enum Part: Hashable { case places, projects }

    var body: some View {
        ScrollViewReader { scroll in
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
                        DiskProjectsHeading(dependencies: dependencies, take: take)
                        DiskProjects(
                            dependencies: dependencies, ringed: ringed(.projects), heard: $heard,
                            take: press, openSettings: openSettings
                        )
                        .part(.projects, $focus, isEnabled: !content.projectStops.isEmpty) {
                            key in used(key, in: .projects, scroll)
                        }
                    }
                }
                .viewPadding()
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .noteKeyboard(focus, in: $isKeyboardUsed)
        .onChange(of: focus) {
            if let focus, !stops(focus).contains(where: { $0 == at }) { at = stops(focus).first }
        }
        .onChange(of: content.placeStops + content.projectStops) { old, new in
            at = new.kept(at, from: old)
        }
    }

    private func stops(_ part: Part) -> [DiskStop] {
        part == .places ? content.placeStops : content.projectStops
    }

    private func ringed(_ part: Part) -> DiskStop? {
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
    private func used(_ key: KeyEquivalent, in part: Part, _ scroll: ScrollViewProxy) -> Bool {
        let stops = stops(part)
        // The list may have the keyboard before it is told where.
        let here = stops.contains { $0 == at } ? at : stops.first
        switch key {
        case .upArrow: at = stops.stop(after: here, by: -1)
        case .downArrow: at = stops.stop(after: here, by: 1)
        case .leftArrow: symbol = .finder
        case .rightArrow: symbol = .copy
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
        if let at {
            scroll.scrollTo(at)
            heard = at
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
