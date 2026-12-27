import Foundation

extension Mac {
    /// Every value of this Mac, read now, as text: the long lists first, then one line for each value with
    /// how it was read and how long that took. So a terminal ends on the lines, not in a list.
    public func report(timedBy clock: some Clock<Duration> = ContinuousClock()) -> String {
        let load = Timed(self.load, by: clock)
        let processes = Timed(self.processes, by: clock)
        let ranked = processes.value?.sorted { ($1.cpuTime, $0.id) < ($0.cpuTime, $1.id) }

        let lines = [
            Line("load", load, value: load.value.map(words)),
            Line(
                "processes", processes, value: ranked.map(words),
                details: ranked.map(heaviest) ?? []
            ),
        ]
        return [
            ranked.map(everyProcess),
            "What Lantern reads on this Mac\n\n" + text(of: lines),
        ].compactMap(\.self).joined(separator: "\n\n")
    }

    private func words(_ load: Load) -> String {
        let averages = [load.oneMinute, load.fiveMinutes, load.fifteenMinutes]
            .map { String(format: "%.2f", $0) }
        return "\(averages[0]), \(averages[1]) and \(averages[2]) over 1, 5 and 15 minutes, "
            + "on \(load.cores) cores"
    }

    private func words(_ processes: [RunningProcess]) -> String {
        let others = processes.count { $0.user != user }
        return "\(processes.count), \(others) of them of other users"
    }

    private func heaviest(of ranked: [RunningProcess]) -> [String] {
        func rows(_ processes: some Sequence<RunningProcess>) -> [String] {
            processes.map { "  \($0.cpuTime.clock.padded(to: 11, .left))  \($0.name)" }
        }
        return ["the heaviest"] + rows(ranked.prefix(5))
            + ["the heaviest of root's"] + rows(ranked.filter { $0.user == 0 }.prefix(1))
    }

    private func everyProcess(_ ranked: [RunningProcess]) -> String {
        func row(_ time: String, _ id: String, _ user: String, _ program: String) -> String {
            "\(time.padded(to: 12, .left))  \(id.padded(to: 5, .left))  "
                + "\(user.padded(to: 5, .left))  \(program)"
        }
        let rows = ranked.map { row($0.cpuTime.clock, "\($0.id)", "\($0.user)", $0.path) }
        return "Every process, by the CPU time it has used\n\n"
            + ([row("CPU time", "id", "user", "program")] + rows).joined(separator: "\n")
    }
}

/// What a reader gave, and how long it took to give it.
private struct Timed<Value: Sendable> {
    let value: Value?
    let how: String
    let took: Duration

    init(_ reader: any Reader<Value>, by clock: some Clock<Duration>) {
        let start = clock.now
        let reading = reader.read()
        took = start.duration(to: clock.now)
        value = reading.value
        how = reading.how
    }
}

/// One value of the report, in words.
private struct Line {
    let name: String
    let value: String
    let how: String
    let took: String
    let details: [String]

    init(_ name: String, _ timed: Timed<some Sendable>, value: String?, details: [String] = []) {
        self.name = name
        self.value = value ?? "not available"
        how = timed.how
        took =
            timed.took < .milliseconds(1)
            ? "under 1 ms" : "\(Int(timed.took / .milliseconds(1))) ms"
        self.details = details
    }
}

private func text(of lines: [Line]) -> String {
    func width(_ column: (Line) -> String) -> Int { lines.map { column($0).count }.max() ?? 0 }
    let (name, value, how) = (width(\.name), width(\.value), width(\.how))
    return lines.flatMap { line in
        [
            "\(line.name.padded(to: name))  \(line.value.padded(to: value))  "
                + "\(line.how.padded(to: how))  \(line.took)"
        ] + line.details.map { String(repeating: " ", count: name + 2) + $0 }
    }.joined(separator: "\n")
}

extension Duration {
    /// Hours, minutes, seconds and hundredths, as `ps` writes a CPU time: `1:02:03.45`, `0:07.25`.
    fileprivate var clock: String {
        let hundredths = Int(self / .milliseconds(10))
        let (hours, minutes) = (hundredths / 360_000, hundredths / 6_000 % 60)
        let rest = String(format: "%02d.%02d", hundredths / 100 % 60, hundredths % 100)
        return hours > 0
            ? "\(hours):" + String(format: "%02d:", minutes) + rest : "\(minutes):" + rest
    }
}

extension String {
    fileprivate enum Side { case left, right }

    /// With spaces on that side, up to this width.
    fileprivate func padded(to width: Int, _ side: Side = .right) -> String {
        let spaces = String(repeating: " ", count: max(0, width - count))
        return side == .left ? spaces + self : self + spaces
    }
}
