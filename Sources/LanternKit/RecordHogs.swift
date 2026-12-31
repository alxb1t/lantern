import Foundation

/// The question of the Hogs view.
extension Record {
    /// A row lies in the stretch of time in which it ends. One that began before the first stretch counts to it, and
    /// one that ends after the last counts to that.
    func hogs(over period: HogsPeriod, until end: Date) throws -> HogsDay {
        let start = end.second - period.seconds
        // The two times are bound: they are others each minute, and each text is kept prepared for good. The length of a
        // stretch and their number are those of the period.
        let inPeriod = "ends > ?1 AND ends - seconds < ?2"
        // All are whole numbers of ours.
        let stretch = "MIN(MAX((ends - ?1 - 1) / \(period.stretch), 0), \(period.stretches - 1))"
        let times = (SQLValue.int(start), SQLValue.int(end.second))

        var hasRows = [Bool](repeating: false, count: period.stretches)
        for place in try database.rows(
            "SELECT DISTINCT \(stretch) FROM minute WHERE \(inPeriod)", times.0, times.1,
            read: { $0.int(0) })
        {
            hasRows[place] = true
        }

        // The numbers of the names are added up, and only those that are shown are looked up.
        struct Sum {
            var apps: [Int?: Int] = [:]
            var byStretch: [Int]
            var kilobytes = 0
        }
        var sums: [Int: Sum] = [:]
        let rows = try database.rows(
            """
            SELECT name, app, \(stretch), SUM(cpu), MAX(memory)
            FROM minute JOIN process ON minute = ends WHERE \(inPeriod) AND \(Self.possibleUse)
            GROUP BY 1, 2, 3
            """, times.0, times.1
        ) { row in
            (
                name: row.int(0), app: row.isNull(1) ? nil : row.int(1), place: row.int(2),
                cpu: row.int(3), kilobytes: row.int(4)
            )
        }
        for row in rows {
            var sum =
                sums[row.name] ?? Sum(byStretch: Array(repeating: 0, count: period.stretches))
            sum.apps[row.app, default: 0] += row.cpu
            sum.byStretch[row.place] += row.cpu
            sum.kilobytes = max(sum.kilobytes, row.kilobytes)
            sums[row.name] = sum
        }

        let ranked = try sums.map { id, sum in
            (name: try text(ofName: id), sum: sum, cpu: sum.byStretch.reduce(0, +))
        }
        let most = ranked.filter { $0.cpu > 0 }
            .sorted { ($1.cpu, $0.name) < ($0.cpu, $1.name) }
            .prefix(HogsDay.mostProcesses)
        let processes = try most.map { process in
            // The app with the most of its CPU time: of two alike, that of the lower number.
            let app = process.sum.apps.max {
                ($0.value, $1.key ?? 0) < ($1.value, $0.key ?? 0)
            }?.key
            return HogsDay.Hog(
                name: process.name, app: try app.flatMap(\.self).map { try text(ofName: $0) },
                cpuTime: .milliseconds(process.cpu),
                residentBytes: process.sum.kilobytes * 1_024,
                byStretch: process.sum.byStretch.map { .milliseconds($0) })
        }
        return HogsDay(
            period: period, end: end, historyBegan: try firstMinute()?.start, hasRows: hasRows,
            processes: processes)
    }

    private func text(ofName id: Int) throws -> String {
        try database.rows("SELECT text FROM name WHERE id = ?", .int(id)) { $0.text(0) ?? "" }
            .first ?? ""
    }
}
