import LanternKit
import SwiftUI

/// The list of the services, with the detail of the opened one. It scrolls under the header. It is one stop of the
/// keyboard: there Up and Down go from row to row, Return and Space press, and Escape folds the opened one. Page Up
/// and Page Down scroll and leave the row that has the keyboard; the next arrow or press brings it back into sight
/// (plan 14, D7).
struct ServicesView: View {
    /// Nothing before the services are read.
    let services: HogsContent.Services?
    let take: (HogsStep) -> Void
    /// The room that a scroll bar of this Mac takes when it shows.
    let barRoom: Double
    /// What is seen of the list, and how high all of it is.
    @State private var place = ScrollPlace()
    /// Where the view is scrolled to, for Page Up and Page Down.
    @State private var position = ScrollPosition(idType: String.self)
    /// The same heights with how far it is scrolled, which only a key reads. It is no state: a change of it draws
    /// nothing anew, where every step of a scroll would have the view anew.
    @State private var stands = Stands()
    @FocusState private var focus: Part?
    /// The ring shows where the keyboard is, once it is used.
    @State private var isKeyboardUsed = false
    /// The row that the keyboard is at.
    @State private var at: ServiceStop?
    /// What VoiceOver is at. The whole list is one stop of the keyboard, so the arrows take VoiceOver along.
    @AccessibilityFocusState private var heard: ServiceStop?

    private enum Part: Hashable { case list }
    private final class Stands {
        var place = ScrollPlace()
        /// Whether a key was the last to move here, and the row that the keyboard is at was not built since.
        var isSought = false
    }

    var body: some View {
        ScrollViewReader { scroll in
            GeometryReader { outside in
                ScrollView {
                    // Only what is seen is built: there are about a thousand rows when the groups are long.
                    LazyVStack(alignment: .leading, spacing: 0) {
                        if let services, services.isNotGiven {
                            Text(services.headline)
                                .font(.token(.row))
                                .foregroundStyle(Color(ColourToken.textSecondary))
                        } else if let services {
                            ServiceColumnHeader(isWide: services.isCrashLooping)
                            ForEach(services.items) { item in
                                view(of: item, in: services)
                                    .onAppear { hearAgain(item.id, in: services) }
                            }
                        } else {
                            Color.clear.frame(height: 1)
                        }
                    }
                    .viewPadding()
                    .asWide(as: outside.size.width)
                    .roomAtRight(place, bar: barRoom)
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollPosition($position)
                .onScrollGeometryChange(for: ScrollPlace.self) { geometry in
                    ScrollPlace(
                        offset: geometry.contentOffset.y, seen: geometry.containerSize.height,
                        content: geometry.contentSize.height)
                } action: { _, new in
                    stands.place = new
                    // The view draws by the heights alone: how far it is scrolled changes nothing there.
                    let heights = ScrollPlace(seen: new.seen, content: new.content)
                    if place != heights { place = heights }
                }
                .part(.list, $focus) { key in used(key, scroll) }
            }
        }
        .noteKeyboard(focus, in: $isKeyboardUsed)
        .onChange(of: focus) {
            if focus != nil, at == nil { at = services?.stops.first }
        }
        .onChange(of: services?.stops ?? []) { old, new in at = new.kept(at, from: old) }
        .onChange(of: at) { if let at, focus == .list { heard = at } }
        // VoiceOver has gone elsewhere by itself: it is not brought back.
        .onChange(of: heard) { if let heard, heard != at { stands.isSought = false } }
    }

    /// Says whether the key was for the list.
    private func used(_ key: KeyEquivalent, _ scroll: ScrollViewProxy) -> Bool {
        guard let services else { return false }
        switch key {
        case .upArrow: at = services.stops.stop(after: at, by: -1)
        case .downArrow: at = services.stops.stop(after: at, by: 1)
        case .return, .space:
            // The list may have the keyboard before it is told where.
            at = at ?? services.stops.first
            if let at { take(.press(at)) }
        case .pageUp, .pageDown:
            isKeyboardUsed = true
            // Its row may be dropped now, and is built again when a page key brings it back.
            stands.isSought = true
            return position.used(key, at: stands.place)
        case .escape:
            guard let opened = services.opened?.id else { return false }
            take(.fold)
            at = .service(opened)
        default: return false
        }
        isKeyboardUsed = true
        stands.isSought = true
        if let at { scroll.scrollTo(services.item(of: at)) }
        return true
    }

    /// The stack drops a row that is far from what is seen, and VoiceOver's place goes with it: a place set for a row
    /// that is not built falls back to nothing. So the keyboard's row takes VoiceOver when it is built after a key.
    private func hearAgain(
        _ item: HogsContent.ServiceItem.ID, in services: HogsContent.Services
    ) {
        guard focus == .list, stands.isSought, let at, services.item(of: at) == item else { return }
        stands.isSought = false
        heard = at
    }

    private func press(_ stop: ServiceStop) {
        isKeyboardUsed = false
        stands.isSought = false
        focus = .list
        at = stop
        take(.press(stop))
    }

    private func hasRing(_ stop: ServiceStop) -> Bool {
        isKeyboardUsed && focus == .list && at == stop
    }

    @ViewBuilder
    private func view(of item: HogsContent.ServiceItem, in services: HogsContent.Services)
        -> some View
    {
        switch item {
        case .service(let row):
            ServiceRowView(
                row: row, isWide: services.isCrashLooping,
                isFocused: hasRing(.service(row.id))
            ) { press(.service(row.id)) }
            .accessibilityFocused($heard, equals: .service(row.id))
            // The stack builds a row when it comes near what is seen and drops it when it has left: the runs of Apple's
            // are read for those rows alone (plan 12, R3-9). Every row is named: whose it is may change while it stays.
            .onAppear { take(.inSight(row.id)) }
            .onDisappear { take(.outOfSight(row.id)) }
        case .detail(let opened):
            ServiceDetailPanel(opened: opened, heard: $heard, hasRing: hasRing, press: press)
        case .group(let group):
            ServiceGroupView(group: group, isFocused: hasRing(.group(group.owner))) {
                press(.group(group.owner))
            }
            .accessibilityFocused($heard, equals: .group(group.owner))
            // A step of room stands before each group but one that is first.
            .padding(.top, item.id == services.items.first?.id ? 0 : Space.seven.points)
        case .more(let owner, let title):
            LinkButton(title) { press(.more(owner)) }
                .focusable(false)
                .focusRing(hasRing(.more(owner)), radius: .radiusControl)
                .accessibilityFocused($heard, equals: .more(owner))
                // Its words begin under the names of the rows.
                .padding(.leading, nameAt - Space.three.points)
                .frame(height: Dimension.rowHeight.points)
        }
    }
}

extension HogsContent.Services {
    /// What stands at this stop of the keyboard.
    fileprivate func item(of stop: ServiceStop) -> HogsContent.ServiceItem.ID {
        switch stop {
        case .finder(let id), .copy(let id): .detail(id)
        case .service, .group, .more: .stop(stop)
        }
    }
}

/// Where the name of a row begins: after the sign of opened or folded, and the room beside it.
private let nameAt = 17.0

/// The widths of the columns in the frames. The name takes the room that the others leave.
private struct ServiceColumns<
    Name: View, Condition: View, Since: View, Runs: View, Exit: View
>: View {
    /// The column of the states is wider where one of them is `crash-looping`.
    let isWide: Bool
    @ViewBuilder let name: Name
    @ViewBuilder let state: Condition
    @ViewBuilder let since: Since
    @ViewBuilder let runs: Runs
    @ViewBuilder let lastExit: Exit

    var body: some View {
        HStack(spacing: 0) {
            name
                .frame(maxWidth: .infinity, alignment: .leading)
                // A long name ends before the next column begins, as in the smallest window.
                .padding(.trailing, Space.three.points)
            state.frame(width: isWide ? 104 : 84.6, alignment: .leading)
            since.frame(width: 90.2, alignment: .leading)
            // Words that are wider than the column reach out to the left, over the empty end of the date.
            runs.fixedSize().frame(width: 67.7, alignment: .trailing)
            lastExit.fixedSize().frame(width: 67.7, alignment: .trailing)
        }
    }
}

private struct ServiceColumnHeader: View {
    let isWide: Bool

    var body: some View {
        ServiceColumns(isWide: isWide) {
            Text(HogsContent.serviceTitle)
        } state: {
            Text(HogsContent.stateTitle)
        } since: {
            Text(HogsContent.sinceTitle)
        } runs: {
            Text(HogsContent.runsTitle)
        } lastExit: {
            Text(HogsContent.lastExitTitle)
        }
        .columnHeader()
    }
}

/// The sign of what is opened or unfolded, and of what is not.
private struct FoldSign: View {
    let isOpen: Bool

    var body: some View {
        Image(systemName: isOpen ? "chevron.down" : "chevron.right")
            .font(.system(size: 9, weight: .semibold))
            .foregroundStyle(Color(ColourToken.textSecondary))
            .frame(width: 11)
            .accessibilityHidden(true)
    }
}

private struct ServiceRowView: View {
    let row: HogsContent.ServiceRow
    let isWide: Bool
    let isFocused: Bool
    let press: () -> Void

    var body: some View {
        let soft = Color(ColourToken.textSecondary)
        ListRowButton(
            isSelected: row.isOpened, isFocused: isFocused, isFlush: true, press: press
        ) {
            ServiceColumns(isWide: isWide) {
                HStack(spacing: Space.three.points) {
                    FoldSign(isOpen: row.isOpened)
                    Text(row.name).fontWeight(.medium).help(row.tooltip)
                }
            } state: {
                state
            } since: {
                Text(row.since).foregroundStyle(soft)
            } runs: {
                Text(row.runs)
            } lastExit: {
                Text(row.lastExit)
                    .foregroundStyle(row.isLastExitSoft ? soft : Color(ColourToken.textPrimary))
            }
        }
        .accessibilityLabel(row.spoken)
        .accessibilityValue(row.isOpened ? "opened" : "folded")
    }

    /// A state that is not well has its mark and its colour.
    @ViewBuilder private var state: some View {
        let status = row.state.status
        if status == .ok {
            Text(row.stateWords).foregroundStyle(Color(ColourToken.textSecondary))
        } else {
            HStack(spacing: Space.two.points) {
                StateMark(status: status)
                Text(row.stateWords).fontWeight(.semibold)
            }
            .foregroundStyle(Color(status.colour))
        }
    }
}

private struct ServiceGroupView: View {
    let group: HogsContent.ServiceGroup
    let isFocused: Bool
    let press: () -> Void

    var body: some View {
        let soft = Color(ColourToken.textSecondary)
        ListRowButton(isFocused: isFocused, isFlush: true, height: 30, press: press) {
            HStack(spacing: Space.three.points) {
                FoldSign(isOpen: group.isUnfolded)
                Text(group.title).fontWeight(.semibold)
                Text(verbatim: "\(group.count)").foregroundStyle(soft)
                Spacer(minLength: 0)
                Text(group.note).foregroundStyle(soft)
            }
        }
        .accessibilityLabel(
            [group.title, "\(group.count)", group.note].filter { !$0.isEmpty }
                .joined(separator: ", ")
        )
        .accessibilityValue(group.isUnfolded ? "unfolded" : "folded")
    }
}

/// The detail of the opened service, on a panel under its row.
private struct ServiceDetailPanel: View {
    let opened: HogsContent.OpenedService
    let heard: AccessibilityFocusState<ServiceStop?>.Binding
    let hasRing: (ServiceStop) -> Bool
    let press: (ServiceStop) -> Void

    private typealias Words = HogsContent.OpenedService

    var body: some View {
        VStack(alignment: .leading, spacing: Space.five.points) {
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 0, verticalSpacing: 5) {
                line(
                    Words.commandTitle, opened.command, type: .path, help: opened.commandTooltip)
                line(
                    Words.definedInTitle, opened.definedIn, type: .path,
                    help: opened.definedInTooltip)
                line(Words.startsTitle, opened.starts)
                line(Words.lastRunTitle, opened.lastRun)
                line(Words.failedTitle, opened.failed)
            }
            HStack(spacing: Space.four.points) {
                button(
                    Words.showInFinderTitle, symbol: SymbolAction.showInFinder.symbol,
                    stop: .finder(opened.id))
                button(
                    opened.copyTitle, symbol: SymbolAction.copyPath.symbol,
                    stop: .copy(opened.id))
            }
            .disabled(opened.path == nil)
            // As high as in the frames: the system's buttons are higher, and reach out by a point above and below.
            .frame(height: 22)
        }
        .font(.token(.row))
        // The edge of the panel is its first point.
        .padding(EdgeInsets(top: 11, leading: 17, bottom: 13, trailing: 13))
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(.inWindow)
        .padding(.top, Space.three.points)
    }

    /// `help` is what the pointer shows on words that may be cut.
    private func line(
        _ title: String, _ words: String, type: TypeToken = .row, help: String? = nil
    ) -> some View {
        GridRow {
            Text(title)
                .foregroundStyle(Color(ColourToken.textSecondary))
                .frame(width: 84, height: 16, alignment: .leading)
                // It is said with its words.
                .accessibilityHidden(true)
            text(words, help: help)
                .font(.token(type))
                .lineLimit(4)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 16)
                .accessibilityLabel("\(title): \(words)")
        }
    }

    /// The words of a line, with their tooltip where they have one: it stands on the text itself.
    @ViewBuilder private func text(_ words: String, help: String?) -> some View {
        if let help {
            Text(words).help(help)
        } else {
            Text(words)
        }
    }

    private func button(_ title: String, symbol: String, stop: ServiceStop) -> some View {
        PushButton(title, symbol: symbol) { press(stop) }
            .focusable(false)
            .focusRing(hasRing(stop), radius: .radiusControl)
            .accessibilityFocused(heard, equals: stop)
    }
}
