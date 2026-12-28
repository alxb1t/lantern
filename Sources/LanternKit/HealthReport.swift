import Foundation

extension Mac {
    /// The values of the health of this Mac, each read once, as text: one line for each, with its name, its figure and
    /// unit, its state and its line of words, as the view says them. Nothing is written, and there is no trend: that
    /// takes the days of a record.
    public func healthReport(clock: ClockStyle, now: Date = Date()) -> String {
        let history = HealthHistory(health: healthNow(at: now), isAsked: true)
        let rows = HealthContent(history, now: now, clock: clock).rows.map { row in
            [
                row.name, row.figure.text, row.unit ?? "", row.status.map { "\($0)" } ?? "",
                row.line ?? "",
            ]
        }
        // A figure without a unit, such as `not available`, asks for no room beside the others.
        let widths = (0..<4).map { column in
            rows.filter { column != 1 || !$0[2].isEmpty }.map { $0[column].count }.max() ?? 0
        }
        return rows.map { row in
            zip(row, widths).map { $0.padded(to: $1) }.joined(separator: "  ") + "  " + row[4]
        }.map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: "\n")
    }

    /// What this Mac gives now. What is counted over a day is nothing: only an engine can tell it.
    private func healthNow(at now: Date) -> Health {
        func dated<Value>(_ value: Value?) -> Dated<Value>? { value.map { Dated($0, date: now) } }
        let pressure = pressure.read().value
        let memory = memory.read().value
        return Health(
            battery: dated(battery.read().value), drive: dated(drive.read().value),
            heat: dated(
                heat.read().value.map {
                    Heat(
                        state: $0, degrees: temperatures.read().value?.hottestCore?.degrees,
                        secondsAboveNominal: 0)
                }),
            memory: dated(
                pressure == nil && memory == nil
                    ? nil : MemoryUse(pressure: pressure, memory: memory)),
            crashes: dated(crashes.read().value.map(CrashCount.init)))
    }
}
