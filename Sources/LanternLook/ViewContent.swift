import AppKit
import LanternKit
import SwiftUI

// What each of the four views puts into the window.

/// What stands under the header, from its top left. It has the whole room under it, and keeps the paddings of the
/// window itself, so that what scrolls does so up to the edge.
struct ViewContent: View {
    let model: WindowModel

    var body: some View {
        switch model.view {
        case .load:
            if let load = model.load {
                LoadView(content: load, take: model.steps.takeStep, barRoom: model.barRoom)
            } else {
                Color.clear
            }
        case .hogs:
            if let hogs = model.hogs {
                HogsView(content: hogs, take: model.steps.takeService, barRoom: model.barRoom)
            } else {
                Color.clear
            }
        case .disk:
            if let disk = model.disk {
                DiskView(
                    content: disk, pointed: model.pointed, setPointed: { model.pointed = $0 },
                    take: model.steps.takeDisk, openSettings: model.pressSettings,
                    barRoom: model.barRoom)
            } else {
                Color.clear
            }
        case .health:
            if let health = model.health {
                HealthView(content: health, barRoom: model.barRoom)
            } else {
                Color.clear
            }
        }
    }
}

extension View {
    /// The paddings of the window round what stands under the header.
    func viewPadding() -> some View {
        padding(.horizontal, Dimension.contentPaddingSide.points)
            .padding(.bottom, Dimension.contentPaddingBottom.points)
    }

    /// For what stands in a scroll view: it is as wide as the view itself, whether a bar shows or not, so that nothing
    /// moves when one comes (plan 10, D15). A bar that takes room makes the inside of the scroll view narrower, and
    /// stands in the padding at the right.
    func asWide(as view: Double) -> some View {
        frame(width: view, alignment: .leading)
            // To the scroll view it is as wide as its inside, so that it begins at the left of that.
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
    }

    /// For what stands in a scroll view: tells what reaches out of it at the right how much room is left there.
    func roomAtRight(_ place: ScrollPlace, bar: Double) -> some View {
        environment(\.roomAtRight, place.roomAtRight(ofBar: bar))
    }

    /// For a scroll view that the keyboard scrolls: keeps where it stands.
    func keyScrolled(_ position: Binding<ScrollPosition>, _ place: Binding<ScrollPlace>)
        -> some View
    {
        scrollBounceBehavior(.basedOnSize)
            .scrollPosition(position)
            .onScrollGeometryChange(for: ScrollPlace.self) { geometry in
                ScrollPlace(
                    offset: geometry.contentOffset.y, seen: geometry.containerSize.height,
                    content: geometry.contentSize.height)
            } action: { _, new in
                place.wrappedValue = new
            }
    }
}

private struct RoomAtRight: EnvironmentKey {
    static let defaultValue = Double.infinity
}

extension EnvironmentValues {
    /// Set by a view that scrolls: how far something may reach out of its content at the right and be seen whole.
    var roomAtRight: Double {
        get { self[RoomAtRight.self] }
        set { self[RoomAtRight.self] = newValue }
    }
}

extension ScrollPosition {
    /// Scrolls as this key says. Says whether it is a key that scrolls.
    mutating func used(_ key: KeyEquivalent, at place: ScrollPlace) -> Bool {
        let step: ScrollStep
        switch key {
        case .upArrow: step = .up
        case .downArrow: step = .down
        case .pageUp: step = .pageUp
        case .pageDown: step = .pageDown
        default: return false
        }
        scrollTo(y: place.offset(after: step))
        return true
    }
}

/// What stands in the header beside the name of the view, such as the list switch of Hogs.
struct ViewHeaderLeft: View {
    let model: WindowModel

    var body: some View {
        switch model.view {
        case .hogs:
            if let hogs = model.hogs {
                HeaderSwitch(
                    label: "List", choices: HogsList.allCases, chosen: hogs.list, name: \.name,
                    choose: model.steps.takeList)
            }
        case .load, .disk, .health: EmptyView()
        }
    }
}

/// What stands at the right of the header, after the lantern sign: a read time, a switch, a count, a button.
struct ViewHeaderRight: View {
    let model: WindowModel

    var body: some View {
        switch model.view {
        case .load, .health:
            HeaderNote(words: model.content.readTime)
        case .hogs:
            if let hogs = model.hogs, hogs.list == .processes {
                HeaderSwitch(
                    label: "Period", choices: HogsPeriod.allCases, chosen: hogs.period,
                    name: \.name, choose: model.steps.takePeriod)
            } else if let services = model.hogs?.services {
                HeaderNote(words: services.headline)
            }
        case .disk:
            if let disk = model.disk {
                // With the room of the sign before them, the two stand as the frames have them.
                HStack(spacing: 14) {
                    HeaderNote(words: disk.header)
                    RescanButton(isScanning: disk.isScanning) { model.steps.takeDisk(.rescan) }
                }
            }
        }
    }
}

/// Words in the header that take no click, such as a read time or a count.
private struct HeaderNote: View {
    let words: String

    var body: some View {
        Text(words)
            .font(.token(.caption))
            .foregroundStyle(Color(ColourToken.textSecondary))
            .allowsHitTesting(false)
    }
}

/// `Rescan` in the header of Disk, one stop of the keyboard. While a scan runs it is dimmed and takes no press, and stays
/// a stop: one that went would take the keyboard with it.
private struct RescanButton: View {
    let isScanning: Bool
    let press: () -> Void
    @FocusState private var focus: Part?
    @State private var isKeyboardUsed = false

    private enum Part: Hashable { case button }

    var body: some View {
        PushButton(DiskContent.rescanTitle, symbol: "arrow.clockwise", press: press)
            .focusable(false)
            .disabled(isScanning)
            .focusRing(isKeyboardUsed && focus != nil, radius: .radiusControl)
            .part(.button, $focus) { key in
                guard key == .space || key == .return else { return false }
                isKeyboardUsed = true
                if !isScanning { press() }
                return true
            }
            .noteKeyboard(focus, in: $isKeyboardUsed)
            // As high as in the frames: the system's button reaches out by a point above and below.
            .frame(height: 22)
    }
}

/// A switch in the header, or beside a heading, as one stop of the keyboard: there Left and Right change it. The ring
/// shows where the keyboard is, once it is used. For VoiceOver it is one element, that of the stop.
struct HeaderSwitch<Choice: Hashable & Sendable>: View {
    let label: String
    let choices: [Choice]
    let chosen: Choice
    let name: (Choice) -> String
    let choose: (Choice) -> Void
    /// Says that the keyboard has come to it, not by a click, so that a view that scrolls brings it into sight.
    var reached: () -> Void = {}
    /// Says whether the ring shows, where the keyboard is at it, and nothing where it is not.
    var keyboard: (Bool?) -> Void = { _ in }
    @FocusState private var focus: Part?
    @State private var isKeyboardUsed = false

    private enum Part: Hashable { case choices }
    private var ring: Bool? { focus == nil ? nil : isKeyboardUsed }

    var body: some View {
        SegmentedSwitch(
            label, choices: choices, selection: Binding(get: { chosen }, set: { click($0) }),
            name: name
        )
        .focusable(false)
        // VoiceOver has the stop behind it in its place.
        .accessibilityHidden(true)
        .focusRingAtEdge(isKeyboardUsed && focus != nil, radius: .radiusControl)
        // The stop stands behind the control: the view of AppKit that draws it takes no keyboard, and as a stop it was
        // passed by.
        .background {
            Color.clear.part(.choices, $focus) { key in
                switch key {
                case .leftArrow: step(-1)
                case .rightArrow: step(1)
                default: return false
                }
                return true
            }
            .spokenSegments(label, value: name(chosen), step: { step($0) })
        }
        .noteKeyboard(focus, in: $isKeyboardUsed)
        .onChange(of: focus) {
            if focus != nil, !NSApplication.shared.isAtAClick { reached() }
        }
        .onChange(of: ring) { keyboard(ring) }
    }

    /// A click takes the keyboard along, without a ring: the stop that had it may go with the choice, as the period
    /// switch does, and Tab would then begin nowhere.
    private func click(_ choice: Choice) {
        isKeyboardUsed = false
        focus = .choices
        choose(choice)
    }

    /// What Left and Right do, and VoiceOver's steps. VoiceOver may be here where the keyboard is not: then the keyboard
    /// comes along as for a click, and no ring shows where it was. The stop that had it may go with the choice.
    private func step(_ by: Int) {
        let next = choices.next(to: chosen, by: by)
        guard focus != nil else {
            if let next { click(next) }
            return
        }
        if let next { choose(next) }
        isKeyboardUsed = true
    }
}

extension Array where Element: Equatable {
    /// The choice so many places on from the one that is chosen, as Left and Right go along a segmented control. None
    /// where it would be the same one: at the first and at the last it stays.
    func next(to chosen: Element, by places: Int) -> Element? {
        guard let place = firstIndex(of: chosen) else { return nil }
        let next = Swift.min(Swift.max(place + places, 0), count - 1)
        return next == place ? nil : self[next]
    }
}
