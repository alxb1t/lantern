import Foundation

// What is said of the SSD: its state, its name, its words and its two warnings.

extension Drive {
    package static let name = "SSD"

    /// Whether its own test says so.
    var hasFailed: Bool { selfTest.map { $0 != "Verified" } ?? false }

    /// Without the self-test there is none, but for a wear that is too high.
    public var status: Status? {
        let wear = log?.percentageUsed ?? 0
        if hasFailed { return .warn }
        if wear >= Limits.warnWearPercent { return .warn }
        if wear >= Limits.watchWearPercent { return .watch }
        return selfTest == nil ? nil : .ok
    }

    /// The wear, such as `3%`.
    package var wearInWords: String { log.map { "\($0.percentageUsed)%" } ?? "not available" }

    var popoverWords: String {
        if hasFailed { return "SSD failing" }
        // The wear is told only when it is what is wrong.
        if let log, (status ?? .ok) > .ok { return "SSD wear \(log.percentageUsed)%" }
        return "SSD verified"
    }

    /// Whether the self-test is to be told. Nothing without one.
    var selfTestWarns: Bool? { selfTest == nil ? nil : hasFailed }

    /// Whether the wear is to be told. Nothing when the drive does not give it.
    var wearWarns: Bool? { log.map { $0.percentageUsed >= Limits.warnWearPercent } }

    /// The title and the text of the notification of a failed self-test.
    static let selfTestNoticeWords = (
        "SSD: self-test failing", "The self-test no longer reads Verified."
    )

    /// The same for the wear.
    static func wearNoticeWords(_ drive: Drive?) -> (String, String) {
        let used = drive?.log?.percentageUsed ?? 0
        return ("SSD: wear \(used)%", "The drive has reached its rated wear.")
    }
}

extension HealthWords {
    /// The self-test leads the row. Without it there may still be the wear.
    init?(_ drive: Drive) {
        if drive.selfTest == nil, drive.log == nil { return nil }
        self.init(
            drive.selfTest.map { .value($0) } ?? .missing("not available"), status: drive.status,
            unit: "self-test", line: "Wear: \(drive.wearInWords).")
    }
}
