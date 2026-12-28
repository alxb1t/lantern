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
}
