import Foundation

// The words of the rows of the Health view: `docs/design/SPEC.md`, section 5.4, with the changes of plan 06.
// What each value says stands in its own file, such as `HealthBattery.swift`.

extension HealthRow {
    /// The row of one value of the view. What is not there says whether it may still come.
    init(_ value: HealthValue, in history: HealthHistory, now: Date, clock: ClockStyle) {
        let words =
            history.health.words(of: value, clock: clock)
            ?? HealthWords(.missing(history.isAsked ? "not available" : "reading"))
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
struct HealthWords {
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
    package var name: String {
        switch self {
        case .battery: Battery.name
        case .drive: Drive.name
        case .heat: Heat.name
        case .memory: MemoryUse.name
        case .crashes: CrashCount.name
        case .disk: Disk.name
        }
    }
}

extension Health {
    /// Nothing for a value of which nothing is there.
    fileprivate func words(of value: HealthValue, clock: ClockStyle) -> HealthWords? {
        switch value {
        case .battery: (battery?.value).map(HealthWords.init)
        case .drive: (drive?.value).flatMap(HealthWords.init)
        case .heat: (heat?.value).map(HealthWords.init)
        case .memory: (memory?.value).flatMap(HealthWords.init)
        case .crashes: (crashes?.value).map { HealthWords($0, clock: clock) }
        case .disk: nil
        }
    }
}
