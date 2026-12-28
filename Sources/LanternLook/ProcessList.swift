import LanternKit
import SwiftUI

/// A list of processes with its column headers. The name takes the room; the other columns keep their widths. Nothing
/// in a row can be pressed, so it has no slot at its right and no padding at its sides.
struct ProcessList: View {
    /// The header of the names, which is the title of the list.
    let title: String
    let cpuOfDayTitle: String
    let rows: [LoadContent.Row]

    /// The widths of the columns in the frames.
    private static let app = 112.8
    private static let figure = 79.0

    var body: some View {
        VStack(spacing: 0) {
            header
            ForEach(rows.indices, id: \.self) { place in
                row(rows[place])
            }
        }
    }

    private var header: some View {
        columns(
            name: Text(title), app: Text(LoadContent.appTitle), cpu: Text(LoadContent.cpuTitle),
            cpuOfDay: Text(cpuOfDayTitle), memory: Text(LoadContent.memoryTitle)
        )
        .font(.token(.caption))
        .fontWeight(.medium)
        .foregroundStyle(Color(ColourToken.textSecondary))
        .lineLimit(1)
        // The hairline is the last point of the header.
        .frame(height: 26)
        .padding(.bottom, 1)
        .overlay(alignment: .bottom) {
            Color(ColourToken.lineHair).frame(height: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func row(_ row: LoadContent.Row) -> some View {
        let soft = Color(ColourToken.textSecondary)
        return ListRow(isFlush: true) {
            columns(
                name: Text(row.name).fontWeight(.medium),
                app: Text(row.app).foregroundStyle(soft), cpu: Text(row.cpu),
                cpuOfDay: Text(row.cpuOfDay).foregroundStyle(soft),
                memory: Text(row.memory).foregroundStyle(soft))
        }
        .accessibilityElement(children: .combine)
    }

    private func columns(
        name: some View, app: some View, cpu: some View, cpuOfDay: some View, memory: some View
    ) -> some View {
        HStack(spacing: 0) {
            name
                .frame(maxWidth: .infinity, alignment: .leading)
                // A long name ends before the next column begins, as in the smallest window.
                .padding(.trailing, Space.three.points)
            app.frame(width: Self.app, alignment: .leading)
            cpu.frame(width: Self.figure, alignment: .trailing)
            cpuOfDay.frame(width: Self.figure, alignment: .trailing)
            memory.frame(width: Self.figure, alignment: .trailing)
        }
    }
}
