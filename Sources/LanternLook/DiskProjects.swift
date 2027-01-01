import LanternKit
import SwiftUI

/// The heading of the dependency folders, with their count and the switch of the sort.
struct DiskProjectsHeading: View {
    let dependencies: DiskContent.Dependencies
    let take: (DiskStep) -> Void
    /// The keyboard has come to the switch.
    let reached: () -> Void
    /// The switch has the keyboard: it stays until that is handed on, also where its count has gone.
    let isHeld: Bool
    /// What the switch says of the keyboard there.
    let keyboard: (Bool?) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            title
            if let unread = dependencies.unread {
                Text(unread)
                    .font(.token(.caption))
                    .foregroundStyle(Color(ColourToken.textSecondary))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(height: TypeToken.caption.line)
            }
        }
        .padding(.top, Space.eight.points)
        .padding(.bottom, Space.two.points)
    }

    private var title: some View {
        HStack(spacing: Space.four.points) {
            Group {
                Text(DiskContent.Dependencies.title).fontWeight(.semibold)
                if let count = dependencies.count {
                    Text(count).foregroundStyle(Color(ColourToken.textSecondary))
                }
            }
            .font(.token(.body))
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if dependencies.count != nil || isHeld {
                Text(DiskContent.Dependencies.sortTitle)
                    .font(.token(.caption))
                    .foregroundStyle(Color(ColourToken.textSecondary))
                    .accessibilityHidden(true)
                HeaderSwitch(
                    label: DiskContent.Dependencies.sortTitle, choices: DiskSort.allCases,
                    chosen: dependencies.sort, name: \.name, choose: { take(.sort($0)) },
                    reached: reached, keyboard: keyboard)
            }
        }
        .lineLimit(1)
    }
}

/// The projects under their column headers, or why there is none.
struct DiskProjects: View {
    let dependencies: DiskContent.Dependencies
    let ringed: DiskStop?
    let heard: AccessibilityFocusState<DiskStop?>.Binding
    let take: (DiskStep) -> Void
    let openSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let message = dependencies.message {
                empty(message)
            } else {
                ShareHeader(
                    shares: DiskColumns.projects, titles: DiskContent.Dependencies.columnTitles)
                ForEach(dependencies.rows, id: \.path) { row in
                    view(of: row)
                        .id(DiskStop.project(row.path))
                }
                if let more = dependencies.more {
                    LinkButton(more) { take(.showMore) }
                        .focusable(false)
                        .focusRing(ringed == .showMore, radius: .radiusControl)
                        .accessibilityFocused(heard, equals: .showMore)
                        // Its words begin under the names.
                        .padding(.leading, -Space.three.points)
                        .frame(height: Dimension.rowHeight.points)
                        .id(DiskStop.showMore)
                }
                ForEach(dependencies.elsewhere, id: \.path) { row in
                    view(of: row)
                        .id(DiskStop.project(row.path))
                }
                ForEach(dependencies.cutOff, id: \.path) { row in
                    view(of: row)
                        .id(DiskStop.project(row.path))
                    DiskNote(words: DiskContent.notReadLine, isPastASign: false)
                        .padding(.bottom, Space.three.points)
                }
            }
        }
    }

    private func view(of row: DiskContent.Project) -> some View {
        let soft = Color(ColourToken.textSecondary)
        let stop = DiskStop.project(row.path)
        return ListRow(isFocused: ringed == stop, isFlush: true) {
            ShareColumns(shares: DiskColumns.projects) {
                name(row).cell(.leading)
                Text(row.folders).foregroundStyle(soft).cell()
                Text(row.size).fontWeight(row.isOld ? .semibold : nil).cell()
                Text(row.touched)
                    .fontWeight(row.isOld ? .semibold : nil)
                    .foregroundStyle(row.isOld ? Color(ColourToken.textPrimary) : soft)
                    .cell()
            }
        }
        .help(row.path)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.spoken)
        .accessibilityFocused(heard, equals: stop)
    }

    /// The name, and after it where the project lies, as in the row of a known place. The path is cut first.
    private func name(_ row: DiskContent.Project) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.four.points) {
            Text(row.name)
                .fontWeight(row.isOld ? .semibold : .medium)
                .layoutPriority(1)
            Text(row.shownPath)
                .font(.token(.path))
                .foregroundStyle(Color(ColourToken.textSecondary))
                .truncationMode(.middle)
        }
        // A long path ends before the next column, as in the smallest window.
        .padding(.trailing, Space.three.points)
    }

    /// A code folder that is not on this Mac, or that was not read to its end: as a place that is not found, its name
    /// soft and no size.
    private func view(of row: DiskContent.Unsized) -> some View {
        let soft = Color(ColourToken.textSecondary)
        let stop = DiskStop.project(row.path)
        return ListRow(isFocused: ringed == stop, isFlush: true) {
            ShareColumns(shares: DiskColumns.projects) {
                Text(row.name)
                    .fontWeight(.medium)
                    .foregroundStyle(soft)
                    .truncationMode(.middle)
                    .padding(.trailing, Space.three.points)
                    .cell(.leading)
                Text("").cell()
                // Wider than its column in a narrow window: the one before it is empty.
                Text(row.words).foregroundStyle(soft).wholeCell()
                Text("").cell()
            }
        }
        .help(row.path)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.spoken)
        .accessibilityFocused(heard, equals: stop)
    }

    /// The small drawing, and under it the line and its button.
    private func empty(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: Space.five.points) {
            GroundDrawingView()
            HStack(spacing: Space.six.points) {
                Text(message)
                    .font(.token(.row))
                    .foregroundStyle(Color(ColourToken.textSecondary))
                if dependencies.offersSettings {
                    PushButton(DiskContent.settingsTitle, press: openSettings)
                        .focusable(false)
                        .focusRing(ringed == .settings, radius: .radiusControl)
                        .accessibilityFocused(heard, equals: .settings)
                        .frame(height: 22)
                }
            }
            .frame(height: 22)
            .id(DiskStop.settings)
        }
        .padding(.top, Space.five.points)
    }
}
