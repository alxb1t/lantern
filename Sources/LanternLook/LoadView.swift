import AppKit
import LanternKit
import SwiftUI

/// The Load view, under the header: the load now, the last 24 hours, what ran at the chosen time, and what uses the CPU
/// now. It scrolls under the header. `docs/design/SPEC.md`, section 5.1.
///
/// Tab goes to the chart, where Left and Right choose and Up, Down, Page Up and Page Down scroll, and then to the three
/// buttons of a choice. Escape clears from anywhere.
struct LoadView: View {
    let content: LoadContent
    var take: (LoadStep) -> Void = { _ in }
    @FocusState private var focus: Part?
    /// The ring shows where the keyboard is, once it is used.
    @State private var isKeyboardUsed = false
    /// Where the view is scrolled to, and what of it is seen.
    @State private var scroll = ScrollPosition(idType: String.self)
    @State private var place = ScrollPlace()

    /// What Tab goes to.
    private enum Part: Hashable { case chart, previous, next, clear }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                LoadFigure(figure: content.figure)
                    .padding(.bottom, Space.six.points)
                DayChartView(
                    chart: content.chart, selection: content.selection, isFocused: hasRing(.chart),
                    take: take,
                    clicked: {
                        isKeyboardUsed = false
                        focus = .chart
                    }
                )
                .part(.chart, $focus) { key in
                    switch key {
                    case .leftArrow: take(.earlierBar)
                    case .rightArrow: take(.laterBar)
                    case .escape: take(.clear)
                    case .upArrow: scrollTo(.up)
                    case .downArrow: scrollTo(.down)
                    case .pageUp: scrollTo(.pageUp)
                    case .pageDown: scrollTo(.pageDown)
                    default: return false
                    }
                    isKeyboardUsed = true
                    return true
                }
                if let selection = content.selection {
                    line(selection)
                        .padding(.top, Space.seven.points)
                        .padding(.bottom, Space.two.points)
                    if let rows = selection.rows {
                        ProcessList(
                            title: LoadContent.thenTitle, cpuOfDayTitle: content.cpuOfDayTitle,
                            rows: rows)
                    }
                }
                ProcessList(
                    title: LoadContent.nowTitle, cpuOfDayTitle: content.cpuOfDayTitle,
                    rows: content.rows
                )
                .padding(.top, spaceAboveNow)
            }
            .padding(.horizontal, Dimension.contentPaddingSide.points)
            .padding(.bottom, Dimension.contentPaddingBottom.points)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollPosition($scroll)
        .onScrollGeometryChange(for: ScrollPlace.self) { geometry in
            ScrollPlace(
                offset: geometry.contentOffset.y, seen: geometry.containerSize.height,
                content: geometry.contentSize.height)
        } action: { _, new in
            place = new
        }
        // A button that goes, or that cannot be used any more, leaves the keyboard to the chart.
        .onChange(of: content.selection) {
            let selection = content.selection
            let isGone =
                switch focus {
                case .previous?: selection?.hasPrevious != true
                case .next?: selection?.hasNext != true
                case .clear?: selection == nil
                case .chart?, nil: false
                }
            if isGone { focus = .chart }
        }
        .onChange(of: focus) {
            isKeyboardUsed = NSApplication.shared.currentEvent?.type == .keyDown
        }
    }

    private func scrollTo(_ step: ScrollStep) {
        scroll.scrollTo(y: place.offset(after: step))
    }

    /// Under a list of then, under the line alone, and under the chart.
    private var spaceAboveNow: Double {
        guard let selection = content.selection else { return Space.five.points }
        return selection.rows == nil ? 0 : Space.eight.points
    }

    private func hasRing(_ part: Part) -> Bool { isKeyboardUsed && focus == part }

    /// The line of a choice: its time, what there is to say of it, and `‹`, `›` and `Clear`. Where the words do not
    /// fit, as in the smallest window, the word of a peak goes and its mark stays.
    private func line(_ selection: LoadContent.Selection) -> some View {
        HStack(spacing: Space.five.points) {
            ViewThatFits(in: .horizontal) {
                words(selection, spacing: Space.five.points, namesOverload: true)
                words(selection, spacing: Space.three.points, namesOverload: false)
            }
            // It has all the room that the buttons leave.
            .frame(maxWidth: .infinity, alignment: .leading)
            peakButton(.previousPeak, .previousPeak, .previous, isEnabled: selection.hasPrevious)
            peakButton(.nextPeak, .nextPeak, .next, isEnabled: selection.hasNext)
            PushButton(LoadContent.clearTitle) { take(.clear) }
                // Escape, wherever the keyboard is.
                .keyboardShortcut(.cancelAction)
                .focusable(false)
                .focusRing(hasRing(.clear), radius: .radiusControl)
                .part(.clear, $focus) { key in press(key, .clear) }
        }
        .lineLimit(1)
        .frame(height: ControlLook.symbolSide)
    }

    private func words(
        _ selection: LoadContent.Selection, spacing: Double, namesOverload: Bool
    ) -> some View {
        HStack(spacing: spacing) {
            Text(selection.title)
                .font(.token(.body))
                .fontWeight(.semibold)
            Text(selection.detail)
                .font(.token(.body))
                .foregroundStyle(Color(ColourToken.textSecondary))
            if selection.isOverloaded {
                if namesOverload {
                    HStack(spacing: Space.two.points) {
                        StateMark(status: .watch)
                        Text(LoadContent.Selection.overloaded)
                            .font(.token(.body))
                            .fontWeight(.semibold)
                            .foregroundStyle(Color(ColourToken.stateWatch))
                    }
                    .accessibilityElement(children: .combine)
                } else {
                    StateMark(status: .watch)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(LoadContent.Selection.overloaded)
                }
            }
        }
    }

    private func peakButton(
        _ action: SymbolAction, _ step: LoadStep, _ part: Part, isEnabled: Bool
    ) -> some View {
        SymbolButton(action) { take(step) }
            .focusable(false)
            .disabled(!isEnabled)
            .opacity(isEnabled ? 1 : SidebarItemLook.disabledOpacity)
            .focusRing(hasRing(part), radius: .radiusControl)
            .part(part, $focus, isEnabled: isEnabled) { key in press(key, step) }
    }

    /// Space and Return press the button that has the keyboard, and Escape clears.
    private func press(_ key: KeyEquivalent, _ step: LoadStep) -> Bool {
        switch key {
        case .space, .return: take(step)
        case .escape: take(.clear)
        default: return false
        }
        isKeyboardUsed = true
        return true
    }
}

/// The one large number with its level, or the word that there is no data.
private struct LoadFigure: View {
    let figure: LoadContent.Figure?

    var body: some View {
        Group {
            if let figure {
                HStack(alignment: .firstTextBaseline, spacing: Space.five.points) {
                    Text(figure.number)
                        .font(.token(.figure))
                        .tracking(-0.5)
                    HStack(alignment: .firstTextBaseline, spacing: Space.two.points) {
                        if let mark = figure.mark { StateMark(status: mark) }
                        Text(figure.level)
                            .font(.token(.title))
                            .foregroundStyle(Color(figure.mark?.colour ?? .textPrimary))
                    }
                    Text(figure.words)
                        .font(.token(.body))
                        .foregroundStyle(Color(ColourToken.textSecondary))
                }
                .accessibilityElement(children: .combine)
                // The line of SF Pro puts it so much lower than the frames have it. What stands under it stays.
                .offset(y: -1.5)
            } else {
                Text(LoadContent.noData)
                    .font(.token(.title))
                    .foregroundStyle(Color(ColourToken.textSecondary))
            }
        }
        .lineLimit(1)
        .frame(height: TypeToken.figure.line)
    }
}
