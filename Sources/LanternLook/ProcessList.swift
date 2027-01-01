import LanternKit
import SwiftUI

/// A list of processes with its column headers, that of Load and that of Hogs. The name takes the room; the other
/// columns keep their widths. Nothing in a row can be pressed.
struct ProcessList: View {
    /// A column after that of the names. Its width is that of the frames.
    private struct Column {
        let title: String
        let width: Double
        /// A column of figures, and that of a chart, stands at its right edge.
        var alignment = Alignment.trailing
        var isSoft = false
    }

    /// What stands in a column of one row. A list with a chart has higher rows.
    private enum Cell {
        case words(String)
        case chart(RowChart)

        var isChart: Bool { if case .chart = self { true } else { false } }
    }

    private struct Line {
        let name: String
        let tooltip: String
        /// One for each column, in their order.
        let cells: [Cell]
    }

    /// The header of the names, which is the title of the list.
    private let title: String
    private let columns: [Column]
    private let lines: [Line]

    var body: some View {
        VStack(spacing: 0) {
            header
            ForEach(lines.indices, id: \.self) { place in
                row(lines[place])
            }
        }
    }

    private var header: some View {
        across(name: Text(title)) { place in Text(columns[place].title) }
            .columnHeader()
    }

    private func row(_ line: Line) -> some View {
        ListRow(hasChart: line.cells.contains(where: \.isChart)) {
            across(name: Text(line.name).fontWeight(.medium).help(line.tooltip)) { place in
                view(of: line.cells[place], isSoft: columns[place].isSoft)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func view(of cell: Cell, isSoft: Bool) -> some View {
        switch cell {
        case .words(let words) where isSoft:
            Text(words).foregroundStyle(Color(ColourToken.textSecondary))
        case .words(let words): Text(words)
        case .chart(let chart): chart
        }
    }

    /// The names, and beside them what `cell` gives for each column.
    private func across<Other: View>(
        name: some View, cell: @escaping (Int) -> Other
    ) -> some View {
        HStack(spacing: 0) {
            name
                .frame(maxWidth: .infinity, alignment: .leading)
                // A long name ends before the next column begins, as in the smallest window.
                .padding(.trailing, Space.three.points)
            ForEach(columns.indices, id: \.self) { place in
                cell(place)
                    .frame(width: columns[place].width, alignment: columns[place].alignment)
            }
        }
    }
}

extension ProcessList {
    /// The list of Load: what uses the CPU now, or what did at the chosen time. `title` is the header of the names.
    init(title: String, cpuOfDayTitle: String, rows: [LoadContent.Row]) {
        let (app, figure) = (112.8, 79.0)
        self.title = title
        columns = [
            Column(title: LoadContent.appTitle, width: app, alignment: .leading, isSoft: true),
            Column(title: LoadContent.cpuTitle, width: figure),
            Column(title: cpuOfDayTitle, width: figure, isSoft: true),
            Column(title: LoadContent.memoryTitle, width: figure, isSoft: true),
        ]
        lines = rows.map { row in
            Line(
                name: row.name, tooltip: row.tooltip,
                cells: [row.app, row.cpu, row.cpuOfDay, row.memory].map(Cell.words))
        }
    }

    /// The list of Hogs: the processes that used the most CPU time, each with its chart.
    init(hogs list: HogsContent.Processes) {
        let (column, memory) = (90.2, 79.0)
        title = list.title
        columns = [
            Column(title: HogsContent.appTitle, width: column, alignment: .leading, isSoft: true),
            Column(title: HogsContent.cpuTimeTitle, width: column),
            Column(title: list.chartTitle, width: column),
            Column(title: HogsContent.memoryTitle, width: memory, isSoft: true),
        ]
        lines = list.rows.map { row in
            let chart = RowChart(bars: row.bars, isLit: list.isLit, label: list.chartLabel)
            return Line(
                name: row.name, tooltip: row.tooltip,
                cells: [.words(row.app), .words(row.cpuTime), .chart(chart), .words(row.memory)])
        }
    }
}
