import Foundation
import LanternKit

/// What a reader gave, and how long it took to give it.
struct Timed<Value: Sendable> {
    let value: Value?
    let how: String
    let took: Duration

    init(_ reader: any Reader<Value>, by clock: some Clock<Duration>) {
        self.init(by: clock) { reader.read() }
    }

    init(by clock: some Clock<Duration>, _ read: () -> Reading<Value>) {
        let start = clock.now
        let reading = read()
        took = start.duration(to: clock.now)
        value = reading.value
        how = reading.how
    }
}

/// One value of the report, in words.
struct Line {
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

    /// The words and the details, each made of the value when there is one.
    init<Value>(
        _ name: String, _ timed: Timed<Value>, _ words: (Value) -> String,
        details: (Value) -> [String] = { _ in [] }
    ) {
        self.init(
            name, timed, value: timed.value.map(words), details: timed.value.map(details) ?? [])
    }
}

func text(of lines: [Line]) -> String {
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
    var clock: String {
        let hundredths = Int(self / .milliseconds(10))
        let (hours, minutes) = (hundredths / 360_000, hundredths / 6_000 % 60)
        let rest = String(format: "%02d.%02d", hundredths / 100 % 60, hundredths % 100)
        return hours > 0
            ? "\(hours):" + String(format: "%02d:", minutes) + rest : "\(minutes):" + rest
    }
}

extension String {
    enum Side { case left, right }

    /// With spaces on that side, up to this width.
    func padded(to width: Int, _ side: Side = .right) -> String {
        let spaces = String(repeating: " ", count: max(0, width - count))
        return side == .left ? spaces + self : self + spaces
    }
}
