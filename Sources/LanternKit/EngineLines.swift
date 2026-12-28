import Foundation

extension Minute {
    /// The row in words, on one line: when it ended, how long it was, its load and its five heaviest processes.
    public func line(_ processes: [ProcessUse], timeZone: TimeZone = .current) -> String {
        let length = "\(Int(end.timeIntervalSince(start).rounded())) s"
        let load = String(format: "%.2f", self.load) + " \(level)"
        let heaviest = processes.prefix(5).map { process in
            "\(process.name) \(Int((process.cores * 100).rounded()))%"
                + (process.app.map { " (\($0))" } ?? "")
        }
        return "\(end.clock(in: timeZone))  \(length.padded(to: 5))  load \(load.padded(to: 16))  "
            + (heaviest.isEmpty ? "no process was measured" : heaviest.joined(separator: ", "))
    }
}

extension DateInterval {
    /// A sleep of the Mac in words, on one line that begins as that of a row does.
    public func sleepLine(timeZone: TimeZone = .current) -> String {
        "\(end.clock(in: timeZone))  The Mac slept since \(start.clock(in: timeZone))"
    }
}

extension KnownService {
    /// The service in words, on one line: when it was read, its state and since when, and how its last run ended.
    public func line(at time: Date, timeZone: TimeZone = .current) -> String {
        "\(time.clock(in: timeZone))  \(id.label) is \(state.words) since "
            + "\(since.day(in: timeZone)) \(since.clock(in: timeZone)): \(lastExit.words)"
    }
}

extension ServiceState {
    fileprivate var words: String {
        switch self {
        case .idle: "idle"
        case .running: "running"
        case .failing: "failing"
        case .crashLooping: "crash-looping"
        }
    }
}

extension LastExit {
    fileprivate var words: String {
        switch self {
        case .never: "no run has ended"
        case .code(let code): "exit code \(code)"
        case .signal(let signal): "signal \(signal)"
        }
    }
}

extension Date {
    /// The time of day, such as `17:05:09`.
    fileprivate func clock(in timeZone: TimeZone) -> String {
        formatted(
            Date.VerbatimFormatStyle(
                format: """
                    \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\
                    \(minute: .twoDigits):\(second: .twoDigits)
                    """, timeZone: timeZone, calendar: Calendar(identifier: .gregorian)))
    }

    /// The day, such as `2026-12-31`.
    fileprivate func day(in timeZone: TimeZone) -> String {
        formatted(Date.ISO8601FormatStyle(timeZone: timeZone).year().month().day())
    }
}
