import Foundation

extension EngineCost {
    /// What the engine costs and what now gives way for it, in words, on one line.
    package func line(at time: Date, timeZone: TimeZone = .current) -> String {
        "\(time.clock(in: timeZone))  The engine costs \(overADay.ofOneCore): "
            + (givesWay?.words ?? "nothing gives way any more")
    }
}

extension GivingWay {
    /// The least time between two readings.
    package var words: String {
        "the services are read each \(services.inWords)"
            + (processes.map { ", the processes each \($0.inWords)" } ?? "")
    }
}

extension Double {
    /// A part of one core, such as `0.29% of one core`.
    package var ofOneCore: String { "\(percent) of one core" }

    package var percent: String { String(format: "%.2f%%", self * 100) }
}

extension Duration {
    /// Whole minutes, or seconds: `5 min`, `20 s`.
    package var inWords: String {
        let seconds = Int((self / .seconds(1)).rounded())
        return seconds >= 60 && seconds.isMultiple(of: 60) ? "\(seconds / 60) min" : "\(seconds) s"
    }
}

extension Date {
    /// The time of day, such as `17:05:09`.
    package func clock(in timeZone: TimeZone) -> String {
        formatted(
            Date.VerbatimFormatStyle(
                format: """
                    \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\
                    \(minute: .twoDigits):\(second: .twoDigits)
                    """, timeZone: timeZone, calendar: .gregorian(in: timeZone)))
    }
}
