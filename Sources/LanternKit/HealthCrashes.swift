import Foundation

// What is said of the crashes: their name and their words. They have no state (plan 06, D12), so no warning either,
// and the popover says nothing of them.

extension CrashCount {
    static let name = "Crashes"

    /// They never have one (plan 01, D17).
    var status: Status? { nil }

    var popoverWords: String? { nil }
}

extension HealthWords {
    init(_ crashes: CrashCount, clock: ClockStyle) {
        let reports = crashes.count == 1 ? "report" : "reports"
        self.init(
            .value("\(crashes.count)"), unit: "\(reports) in \(Crashes.days) days",
            line: crashes.newest.map {
                "Newest: \($0.process.shortName), \(clock.dayWords(for: $0.date))."
            } ?? "None on disk.")
    }
}
