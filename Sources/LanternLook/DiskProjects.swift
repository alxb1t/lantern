import LanternKit
import SwiftUI

/// The heading of the dependency folders, with their count and the switch of the sort.
struct DiskProjectsHeading: View {
    let dependencies: DiskContent.Dependencies
    let take: (DiskStep) -> Void
    /// The keyboard has come to the switch.
    let reached: () -> Void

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
            if dependencies.count != nil {
                Text(DiskContent.Dependencies.sortTitle)
                    .font(.token(.caption))
                    .foregroundStyle(Color(ColourToken.textSecondary))
                    .accessibilityHidden(true)
                HeaderSwitch(
                    label: DiskContent.Dependencies.sortTitle, choices: DiskSort.allCases,
                    chosen: dependencies.sort, name: \.name, choose: { take(.sort($0)) },
                    reached: reached)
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
                    withoutASize(
                        row.path, name: row.name, words: DiskContent.notOnThisMac,
                        spoken: row.spoken
                    )
                    .id(DiskStop.project(row.path))
                }
                ForEach(dependencies.cutOff, id: \.path) { row in
                    withoutASize(
                        row.path, name: row.name, words: DiskContent.notRead, spoken: row.spoken
                    )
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
                Text(row.name)
                    .fontWeight(row.isOld ? .semibold : .medium)
                    .padding(.trailing, Space.three.points)
                    .cell(.leading)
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

    /// A code folder that is not on this Mac, or that was not read to its end: as a place that is not found, its name
    /// soft and no size.
    private func withoutASize(_ path: String, name: String, words: String, spoken: String)
        -> some View
    {
        let soft = Color(ColourToken.textSecondary)
        let stop = DiskStop.project(path)
        return ListRow(isFocused: ringed == stop, isFlush: true) {
            ShareColumns(shares: DiskColumns.projects) {
                Text(name)
                    .fontWeight(.medium)
                    .foregroundStyle(soft)
                    .truncationMode(.middle)
                    .padding(.trailing, Space.three.points)
                    .cell(.leading)
                Text("").cell()
                // Wider than its column in a narrow window: the one before it is empty.
                Text(words).foregroundStyle(soft).wholeCell()
                Text("").cell()
            }
        }
        .help(path)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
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
