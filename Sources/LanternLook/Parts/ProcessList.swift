import LanternKit
import SwiftUI

/// A list of processes with its column headers, that of Load and that of Hogs. The name takes the room; the other
/// columns keep their widths. Nothing in a row can be pressed.
struct ProcessList: View {
    /// What stands between the CPU and the memory: in Load a figure of the day, in Hogs the chart of the row.
    private enum Third {
        case words(String)
        case chart(RowChart)

        var isChart: Bool { if case .chart = self { true } else { false } }
    }

    private struct Row {
        let name, tooltip, app, cpu: String
        let third: Third
        let memory: String
    }

    /// The header of the names is the title of the list.
    private let title, appTitle, cpuTitle, thirdTitle, memoryTitle: String
    /// The widths of the columns in the frames: that of the app, and that of each of the two after it.
    private let appWidth, figureWidth: Double
    private let rows: [Row]

    var body: some View {
        VStack(spacing: 0) {
            header
            ForEach(rows.indices, id: \.self) { place in
                view(of: rows[place])
            }
        }
    }

    private var header: some View {
        columns(
            name: Text(title), app: Text(appTitle), cpu: Text(cpuTitle), third: Text(thirdTitle),
            memory: Text(memoryTitle)
        )
        .columnHeader()
    }

    private func view(of row: Row) -> some View {
        let soft = Color(ColourToken.textSecondary)
        return ListRow(hasChart: row.third.isChart) {
            columns(
                name: Text(row.name).fontWeight(.medium).help(row.tooltip),
                app: Text(row.app).foregroundStyle(soft), cpu: Text(row.cpu),
                third: view(of: row.third), memory: Text(row.memory).foregroundStyle(soft))
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func view(of third: Third) -> some View {
        switch third {
        case .words(let words): Text(words).foregroundStyle(Color(ColourToken.textSecondary))
        case .chart(let chart): chart
        }
    }

    private func columns(
        name: some View, app: some View, cpu: some View, third: some View, memory: some View
    ) -> some View {
        HStack(spacing: 0) {
            name
                .frame(maxWidth: .infinity, alignment: .leading)
                // A long name ends before the next column begins, as in the smallest window.
                .padding(.trailing, Space.three.points)
            app.frame(width: appWidth, alignment: .leading)
            cpu.frame(width: figureWidth, alignment: .trailing)
            third.frame(width: figureWidth, alignment: .trailing)
            memory.frame(width: 79, alignment: .trailing)
        }
    }
}

extension ProcessList {
    /// The list of Load: what uses the CPU now, or what did at the chosen time. `title` is the header of the names.
    init(title: String, cpuOfDayTitle: String, rows: [LoadContent.Row]) {
        self.init(
            title: title, appTitle: LoadContent.appTitle, cpuTitle: LoadContent.cpuTitle,
            thirdTitle: cpuOfDayTitle, memoryTitle: LoadContent.memoryTitle,
            appWidth: 112.8, figureWidth: 79,
            rows: rows.map { row in
                Row(
                    name: row.name, tooltip: row.tooltip, app: row.app, cpu: row.cpu,
                    third: .words(row.cpuOfDay), memory: row.memory)
            })
    }

    /// The list of Hogs: the processes that used the most CPU time, each with its chart.
    init(hogs list: HogsContent.Processes) {
        self.init(
            title: list.title, appTitle: HogsContent.appTitle, cpuTitle: HogsContent.cpuTimeTitle,
            thirdTitle: list.chartTitle, memoryTitle: HogsContent.memoryTitle,
            appWidth: 90.2, figureWidth: 90.2,
            rows: list.rows.map { row in
                let chart = RowChart(bars: row.bars, isLit: list.isLit, label: list.chartLabel)
                return Row(
                    name: row.name, tooltip: row.tooltip, app: row.app, cpu: row.cpuTime,
                    third: .chart(chart), memory: row.memory)
            })
    }
}
