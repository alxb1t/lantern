import LanternKit
import SwiftUI

/// The heading of the dependency folders, with their count and the switch of the sort.
struct DiskProjectsHeading: View {
    let dependencies: DiskContent.Dependencies
    let take: (DiskStep) -> Void

    var body: some View {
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
                    chosen: dependencies.sort, name: \.name
                ) { take(.sort($0)) }
            }
        }
        .lineLimit(1)
        .padding(.top, Space.eight.points)
        .padding(.bottom, Space.two.points)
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
                header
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
            }
        }
    }

    private var header: some View {
        let titles = DiskContent.Dependencies.columnTitles
        return ShareColumns(shares: DiskColumns.projects) {
            Text(titles[0]).cell(.leading)
            Text(titles[1]).cell()
            Text(titles[2]).cell()
            Text(titles[3]).cell()
        }
        .columnHeader()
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

    /// The small drawing, and under it the line and its button.
    private func empty(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: Space.five.points) {
            ZStack(alignment: .topLeading) {
                ForEach(LanternDrawing.onGround.indices, id: \.self) { place in
                    PartShape(part: LanternDrawing.onGround[place])
                        .fill(Color(ColourToken.drawingLine))
                }
            }
            .frame(
                width: LanternDrawing.groundSize.width, height: LanternDrawing.groundSize.height
            )
            .accessibilityHidden(true)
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
