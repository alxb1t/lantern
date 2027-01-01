/// What keeps the app from its work, as the popover and the window say it (plan 12, D14). `Overview` has the one place
/// for it.
public enum Trouble: Equatable, Sendable {
    /// The engine does not run, for its record is refused: another Lantern has it, a later one has written it, or it
    /// cannot be opened for any other reason, such as a folder that is refused or lets nothing be written.
    case recordInUse, newerRecord, noRecord
    /// The last row of the minute could not be written. It is so until one is.
    case minuteNotRecorded

    /// Why no engine came of it.
    init(_ refusal: any Error) {
        self =
            switch refusal as? RecordError {
            case .inUse: .recordInUse
            case .newer: .newerRecord
            case .notARecord, nil: .noRecord
            }
    }

    public var words: String {
        switch self {
        case .recordInUse: "Another \(Lantern.name) is using the record."
        case .newerRecord: "The record is from a newer \(Lantern.name)."
        case .noRecord: "\(Lantern.name) cannot open its record."
        case .minuteNotRecorded: "The last minute was not recorded."
        }
    }

    /// What stands in place of `No reading yet`, when it is said why there is none for good: without an engine.
    var wordsForNoData: String? {
        self == .minuteNotRecorded ? nil : words
    }
}
