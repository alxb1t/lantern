import LanternKit
import SwiftUI

/// The list of the processes that used the most CPU time, with its column headers. The name takes the room; the other
/// columns keep their widths. Nothing in a row can be pressed, so it has no slot at its right and no padding at its
/// sides.
struct HogList: View {
    let list: HogsContent.Processes

    /// The widths of the columns in the frames.
    private static let column = 90.2
    private static let memory = 79.0

    var body: some View {
        VStack(spacing: 0) {
            header
            ForEach(list.rows.indices, id: \.self) { place in
                row(list.rows[place])
            }
        }
    }

    private var header: some View {
        columns(
            name: Text(list.title), app: Text(HogsContent.appTitle),
            cpuTime: Text(HogsContent.cpuTimeTitle), chart: Text(list.chartTitle),
            memory: Text(HogsContent.memoryTitle)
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

    private func row(_ row: HogsContent.Row) -> some View {
        let soft = Color(ColourToken.textSecondary)
        return ListRow(hasChart: true, isFlush: true) {
            columns(
                name: Text(row.name).fontWeight(.medium),
                app: Text(row.app).foregroundStyle(soft), cpuTime: Text(row.cpuTime),
                chart: RowChart(bars: row.bars, isLit: list.isLit, label: list.chartLabel),
                memory: Text(row.memory).foregroundStyle(soft))
        }
        .accessibilityElement(children: .combine)
    }

    private func columns(
        name: some View, app: some View, cpuTime: some View, chart: some View,
        memory: some View
    ) -> some View {
        HStack(spacing: 0) {
            name
                .frame(maxWidth: .infinity, alignment: .leading)
                // A long name ends before the next column begins, as in the smallest window.
                .padding(.trailing, Space.three.points)
            app.frame(width: Self.column, alignment: .leading)
            cpuTime.frame(width: Self.column, alignment: .trailing)
            chart.frame(width: Self.column, alignment: .trailing)
            memory.frame(width: Self.memory, alignment: .trailing)
        }
    }
}
