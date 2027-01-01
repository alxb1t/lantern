import Foundation

extension Minute {
    /// The row in words, on one line: when it ended, how long it was, its load and its five heaviest processes.
    public func line(_ processes: [ProcessUse], timeZone: TimeZone = .current) -> String {
        let length = "\(Int(end.timeIntervalSince(start).rounded())) s"
        let load = String(format: "%.2f", self.load) + " \(level)"
        let heaviest = processes.prefix(5).map { process in
            "\(process.name) \(process.cpuInWords)"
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

extension EngineCost {
    /// What the engine costs and what now gives way for it, in words, on one line.
    public func line(at time: Date, timeZone: TimeZone = .current) -> String {
        "\(time.clock(in: timeZone))  The engine costs \(overADay.ofOneCore): "
            + (givesWay?.words ?? "nothing gives way any more")
    }
}

extension GivingWay {
    /// The least time between two readings.
    var words: String {
        "the services are read each \(services.inWords)"
            + (processes.map { ", the processes each \($0.inWords)" } ?? "")
    }
}

extension Double {
    /// A part of one core, such as `0.29% of one core`.
    var ofOneCore: String { "\(percent) of one core" }

    var percent: String { String(format: "%.2f%%", self * 100) }
}

extension Duration {
    /// Whole minutes, or seconds: `5 min`, `20 s`.
    var inWords: String {
        let seconds = Int((self / .seconds(1)).rounded())
        return seconds >= 60 && seconds.isMultiple(of: 60) ? "\(seconds / 60) min" : "\(seconds) s"
    }
}

extension KnownService {
    /// The service in words, on one line: when it was read, its state and since when, and how its last run ended.
    public func line(at time: Date, timeZone: TimeZone = .current) -> String {
        "\(time.clock(in: timeZone))  \(id.name) is \(state.words) since "
            + "\(since.day(in: timeZone)) \(since.clock(in: timeZone)): \(lastExit.words)"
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

extension Health {
    /// The health in words, on one line: when it was read, and each value with its state.
    public func line(at time: Date, timeZone: TimeZone = .current) -> String {
        let values = HealthValue.allCases.map { value in
            (words(for: value) ?? "\(name(of: value)) not available")
                + (status(of: value).map { " (\($0))" } ?? "")
        }
        return "\(time.clock(in: timeZone))  " + values.joined(separator: "; ")
    }

    private func name(of value: HealthValue) -> String {
        switch value {
        case .drive: value.name
        case .battery, .heat, .memory, .crashes, .disk: value.name.lowercased()
        }
    }

    private func words(for value: HealthValue) -> String? {
        switch value {
        case .battery:
            battery.map(\.value).map {
                "battery \($0.capacityPercent)%, \($0.cycles) cycles, \($0.condition)"
            }
        case .drive:
            drive.map(\.value).map {
                "\(Drive.name) \($0.selfTest ?? "not available"), wear \($0.wearInWords)"
            }
        case .heat:
            heat.map(\.value).map {
                "heat \($0.state)" + ($0.degrees.map { String(format: ", %.0f °C", $0) } ?? "")
                    + String(format: ", %.1f h above nominal today", $0.secondsAboveNominal / 3_600)
            }
        case .memory:
            memory.map(\.value).map { use in
                "memory pressure " + (use.pressure.map { "\($0)" } ?? "not available")
                    + (use.memory.map {
                        ", \(BytesInWords.inMemory($0.swapUsedBytes)) of "
                            + "\(BytesInWords.inMemory($0.swapBytes)) swap in use"
                    } ?? "")
            }
        case .crashes: crashes.map { "\($0.value.count) crashes in \(Crashes.days) days" }
        case .disk:
            disk.map(\.value).map {
                "disk \(BytesInWords.onDisk($0.freeBytes)) of \(BytesInWords.onDisk($0.bytes)) free"
            }
        }
    }
}

extension DiskScan {
    /// What a full scan found, in words, on one line: when it was over, how long it took, the known places and the
    /// dependency folders of all projects together.
    public func line(timeZone: TimeZone = .current) -> String {
        let sizes = KnownPlace.allCases.compactMap { place in
            places[place].map { "\(place.name) \($0.answer.words)" }
        }
        let bytes = projects.reduce(0) { $0 + $1.bytes }
        return "\(end.clock(in: timeZone))  The disk was scanned in "
            + "\(Duration.seconds(end.timeIntervalSince(start)).inWords): "
            + sizes.joined(separator: ", ")
            + "; \(projects.count) \(projects.count == 1 ? "project" : "projects") with "
            + "\(BytesInWords.onDisk(bytes)) of dependency folders"
    }
}

extension FolderAnswer {
    fileprivate var words: String {
        switch self {
        case .read(let use): BytesInWords.onDisk(use.bytes)
        case .notAllowed: "not allowed"
        case .notFound: "not found"
        case .notOnThisMac: FolderAnswer.notOnThisMacWords
        case .notRead: FolderAnswer.notReadWords
        }
    }
}

extension Date {
    /// The time of day, such as `17:05:09`.
    func clock(in timeZone: TimeZone) -> String {
        formatted(
            Date.VerbatimFormatStyle(
                format: """
                    \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\
                    \(minute: .twoDigits):\(second: .twoDigits)
                    """, timeZone: timeZone, calendar: .gregorian(in: timeZone)))
    }

    /// The day, such as `2026-12-31`.
    fileprivate func day(in timeZone: TimeZone) -> String {
        formatted(Date.ISO8601FormatStyle(timeZone: timeZone).year().month().day())
    }
}
