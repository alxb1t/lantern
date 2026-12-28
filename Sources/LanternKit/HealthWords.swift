import Foundation

// The words of the rows of the Health view: `docs/design/SPEC.md`, section 5.4, with the changes of plan 06.

extension HealthRow {
    /// The row of one value of the view. What is not there says whether it may still come.
    init(_ value: HealthValue, in history: HealthHistory, now: Date, clock: ClockStyle) {
        let words =
            history.health.words(of: value, clock: clock)
            ?? Words(.missing(history.isAsked ? "not available" : "reading"))
        // Without the figure in front there is no trend either.
        let trend: HealthTrend? =
            if case .value = words.figure {
                HealthTrend(of: value, in: history, now: now, clock: clock)
            } else {
                nil
            }
        self.init(
            value: value, name: value.name, status: words.status, figure: words.figure,
            unit: words.unit, line: words.line, trend: trend)
    }
}

/// What a row says of a value.
private struct Words {
    let figure: HealthRow.Figure
    let status: Status?
    let unit: String?
    let line: String?

    init(
        _ figure: HealthRow.Figure, status: Status? = nil, unit: String? = nil, line: String? = nil
    ) {
        self.figure = figure
        self.status = status
        self.unit = unit
        self.line = line
    }
}

extension HealthValue {
    fileprivate var name: String {
        switch self {
        case .battery: "Battery"
        case .drive: "SSD"
        case .heat: "Heat"
        case .memory: "Memory"
        case .crashes: "Crashes"
        case .disk: Topic.disk.name
        }
    }
}

extension Health {
    /// Nothing for a value of which nothing is there.
    fileprivate func words(of value: HealthValue, clock: ClockStyle) -> Words? {
        switch value {
        case .battery: (battery?.value).map(Words.init)
        case .drive: (drive?.value).flatMap(Words.init)
        case .heat: (heat?.value).map(Words.init)
        case .memory: (memory?.value).flatMap(Words.init)
        case .crashes: (crashes?.value).map { Words($0, clock: clock) }
        case .disk: nil
        }
    }
}

extension Words {
    fileprivate init(_ battery: Battery) {
        let design = battery.designCycles.map { " of \($0)" } ?? ""
        let cycles = battery.cycles == 1 && design.isEmpty ? "cycle" : "cycles"
        // macOS's own word, but for those that all mean normal.
        let condition =
            battery.isNormal
            ? "Normal"
            : battery.condition.prefix(1).uppercased() + battery.condition.dropFirst().lowercased()
        self.init(
            .value("\(battery.capacityPercent)%"), status: battery.status,
            unit: "of design capacity",
            line: "\(battery.cycles)\(design) \(cycles). Condition: \(condition).")
    }

    /// The self-test leads the row. Without it there may still be the wear.
    fileprivate init?(_ drive: Drive) {
        if drive.selfTest == nil, drive.log == nil { return nil }
        self.init(
            drive.selfTest.map { .value($0) } ?? .missing("not available"), status: drive.status,
            unit: "self-test",
            line: "Wear: \(drive.log.map { "\($0.percentageUsed)%" } ?? "not available").")
    }

    fileprivate init(_ heat: Heat) {
        self.init(
            .value(heat.state == .nominal ? "Normal" : "\(heat.state)".capitalized),
            status: heat.state.status, unit: "thermal state",
            line: heat.degrees.map { String(format: "Now %.0f °C.", $0) }
                ?? "Degrees: not available.")
    }

    /// The pressure leads the row, for it carries the state (plan 06, D2). Without it there may still be the swap.
    fileprivate init?(_ use: MemoryUse) {
        if use.pressure == nil, use.memory == nil { return nil }
        self.init(
            use.pressure.map { .value("\($0)".capitalized) } ?? .missing("not available"),
            status: use.pressure?.status, unit: "memory pressure",
            line: "Swap: \(use.memory.map(Self.swap) ?? "not available").")
    }

    /// Such as `7.7 of 9 GB in use`: a unit that is that of the second number is not said twice.
    private static func swap(_ memory: Memory) -> String {
        guard memory.swapUsedBytes > 0 else { return "none in use" }
        let used = BytesInWords.inMemory(memory.swapUsedBytes)
        let all = BytesInWords.inMemory(memory.swapBytes)
        let unit = all.drop { $0 != " " }
        return "\(used.hasSuffix(unit) ? String(used.dropLast(unit.count)) : used) of \(all) in use"
    }

    /// They have no state (plan 06, D12).
    fileprivate init(_ crashes: CrashCount, clock: ClockStyle) {
        let reports = crashes.count == 1 ? "report" : "reports"
        self.init(
            .value("\(crashes.count)"), unit: "\(reports) in \(Crashes.days) days",
            line: crashes.newest.map {
                "Newest: \($0.process), \(clock.dayWords(for: $0.date))."
            } ?? "None on disk.")
    }
}
