import Foundation
import LanternKit
import Synchronization

/// The busy loops that `make peak` makes its peak with.
public protocol BusyLoops: Sendable {
    /// Starts so many, each to end by itself after this time.
    func start(_ count: Int, for duration: Duration) throws
    /// Ends all that still run. It can be called more than once, and at any moment.
    func stop()
}

/// What `make peak` found: the peak that its loops made, and the processes of it (plan 03, D1).
public struct PeakReport: Sendable {
    public let peak: Peak?
    /// Those of the peak, the heaviest first.
    public let processes: [ProcessUse]
    public let loops: Int
    public let cores: Int
    /// The highest load of the run, also when no peak came of it.
    public let highestLoad: Double
    /// So many peaks came of the run.
    var count = 1
    /// The Mac was on battery at some time in the run.
    var wasOnBattery = false
}

extension PeakReport {
    /// The run does not start on battery: there a calm load is read every 5 minutes only, and the peak would be over
    /// before the next reading.
    public struct OnBattery: Error, CustomStringConvertible {
        public let description =
            "`make peak` needs mains power: on battery the load is read only every 5 minutes, and no peak would be "
            + "seen. Plug the Mac in, and run it again."
    }

    /// How long each loop runs.
    static let loopTime = Duration.seconds(240)
    /// Also on a Mac that something else keeps overloaded the run ends, after so long.
    static let longest = Duration.seconds(1_800)
    /// So many processes of the peak are printed.
    private static let shown = 15

    /// The name of the program, and so of its loops.
    public static let program = "peak"

    /// So many loops for each unit of the load of the limit. Each loop adds one to the load, but the load over one
    /// minute climbs towards their number by `1 - e^(-t/60)` only. A peak needs 120 s above the limit and the loops
    /// run for 240 s: with a few more than the limit it gets there too late, with a quarter more after 100 s.
    static let loopsPerLimit = 1.25

    static func usualLoops(cores: Int) -> Int {
        Int((LoadLevel.overloadLimit(cores: cores) * loopsPerLimit).rounded(.up))
    }

    /// The load of the limit, as it is written in the words of the run.
    private static func limitWords(cores: Int) -> String {
        Load.words(for: LoadLevel.overloadLimit(cores: cores))
    }

    /// Makes a peak with busy loops, on an engine of its own with a record in this folder, waits until the peak has
    /// ended, and gives it. No loop runs any more afterwards, however it ends. It throws when its task is cancelled
    /// before the end. The folder is left to the caller, who made it.
    ///
    /// Without a `count` there are a quarter more loops than the limit of the overload, as a load. `say` is told at the
    /// start what will be done. On battery it throws `OnBattery` and starts nothing; a Mac that does not say how it is
    /// powered goes on.
    public static func measure(
        _ mac: Mac, loops: any BusyLoops, count: Int? = nil, in folder: URL,
        time: any EngineTime = SystemTime(), say: (String) -> Void = { _ in }
    ) async throws -> PeakReport {
        try await measure(
            mac, loops: loops, count: count, in: folder, time: time, patience: nil, say: say)
    }

    /// For the tests: with another limit for a reading, and with the engine before it runs.
    static func measure(
        _ mac: Mac, loops: any BusyLoops, count: Int?, in folder: URL, time: any EngineTime,
        patience: Duration?, say: (String) -> Void = { _ in }, before: (Engine) -> Void = { _ in }
    ) async throws -> PeakReport {
        let isOnBattery = { @Sendable in mac.power.read().value?.isOnMains == false }
        if isOnBattery() { throw OnBattery() }
        let cores = mac.load.read().value?.cores ?? ProcessInfo.processInfo.processorCount
        let count = count ?? usualLoops(cores: cores)
        let watch = Watch(time: time)
        let engine = try Engine(mac: mac, folder: folder, time: watch, patience: patience)
        before(engine)

        say(opening(loops: count, cores: cores))
        defer { loops.stop() }
        try loops.start(count, for: loopTime)
        let start = time.now.elapsed
        let pulled = Flag()
        watch.ask { [weak engine] in
            if isOnBattery() { pulled.raise() }
            let passed = time.now.elapsed - start
            // They end by themselves: this takes them out of the system's list.
            if passed >= loopTime { loops.stop() }
            if passed >= longest { return true }
            guard passed >= loopTime, let rows = try? await engine?.minutes(over: .day) else {
                return false
            }
            // Over when the load was not above the limit for as long as ends a peak, counted from the end of the
            // loops at the earliest: until then a peak may still come.
            let loopsEnd = time.now.date - (passed - loopTime) / .seconds(1)
            let lastAbove = rows.compactMap(\.overload?.end).max()
            let quietSince = max(loopsEnd, lastAbove ?? loopsEnd)
            return time.now.date.timeIntervalSince(quietSince) >= Limits.peakIsOver / .seconds(1)
        }

        await withTaskCancellationHandler {
            await engine.run()
        } onCancel: {
            loops.stop()
        }
        try Task.checkCancellation()

        // The record is new, so there is one peak at the most, but for a Mac that slept in the run.
        let peaks = try await engine.peaks(over: .day)
        let peak = peaks.max {
            $0.stretch.duration < $1.stretch.duration
        }
        var processes: [ProcessUse] = []
        if let peak { processes = try await engine.processes(in: peak.stretch) }
        let highest = try await engine.minutes(over: .day).map(\.load).max()
        return PeakReport(
            peak: peak, processes: processes, loops: count, cores: cores, highestLoad: highest ?? 0,
            count: peaks.count, wasOnBattery: pulled.isUp || isOnBattery())
    }

    static func opening(loops: Int, cores: Int) -> String {
        "Starts \(loops) busy loops for \(loopTime.inWords), on a Mac with \(cores) cores, overloaded above "
            + "\(limitWords(cores: cores)), and watches with an engine of its own until the peak has ended. It needs "
            + "mains power. It "
            + "takes about 10 min, or somewhat more when the load falls slowly. Ctrl-C ends it at once, with all its loops. Do nothing else heavy meanwhile."
    }

    /// Why the run is red. Nothing when it shows what it is to show.
    public var failure: String? {
        guard let peak else {
            if wasOnBattery {
                return
                    "No peak came, and the Mac was on battery in the run: there the load is read only every 5 "
                    + "minutes. Plug it in, and run `make peak` again."
            }
            return "No peak came: the load is to be above \(Self.limitWords(cores: cores)) for "
                + "\(Limits.shortestPeak.inWords), and the highest that was read is "
                + "\(highestLoad.oneDecimal). More loops may lift it: make peak LOOPS="
                // Never fewer than it starts by itself, with which an idle Mac gets there.
                + "\(max(loops + cores, Self.usualLoops(cores: cores)))"
        }
        if peak.goesOn {
            return
                "The load did not fall below the limit of the overload for \(Limits.peakIsOver.inWords), and "
                + "the run has ended after \(Self.longest.inWords): something else keeps this Mac "
                + "busy. Try again when it is quiet."
        }
        if count > 1 {
            return
                "The record has \(count) peaks, and it is to have one: the Mac slept, or something else overloaded "
                + "it in the run. Try again when it is quiet."
        }
        let first = processes.first?.name
        guard first == Self.program else {
            return "`\(Self.program)` is not the first in the list: "
                + (first.map { "`\($0)` is" } ?? "the list is empty")
        }
        return nil
    }

    /// The peak and its processes, the heaviest first.
    public func text(timeZone: TimeZone = .current) -> String {
        guard let peak else { return "No peak" }
        let seconds = Int(peak.stretch.duration.rounded())
        let from = peak.stretch.start.clock(in: timeZone)
        let to = peak.stretch.end.clock(in: timeZone)
        let head =
            "Peak, \(from) to \(to), \(seconds / 60) min \(seconds % 60) s, "
            + "highest load \(peak.load.oneDecimal) on \(peak.cores) cores"
        let rows =
            [["name", "App", "CPU", "Memory"]]
            + processes.prefix(Self.shown).map { process in
                [
                    process.name, process.app ?? "-",
                    process.cpuInWords,
                    BytesInWords.inMemory(process.residentBytes),
                ]
            }
        let widths = (0..<4).map { column in rows.map { $0[column].count }.max() ?? 0 }
        let lines = rows.map { row in
            "  "
                + [
                    row[0].padded(to: widths[0]), row[1].padded(to: widths[1]),
                    row[2].padded(to: widths[2], .left), row[3].padded(to: widths[3], .left),
                ].joined(separator: "  ")
        }
        return ([head] + lines).joined(separator: "\n")
    }
}

extension Double {
    fileprivate var oneDecimal: String { String(format: "%.1f", self) }
}

/// Says that something was seen once.
private final class Flag: Sendable {
    private let state = Mutex(false)
    var isUp: Bool { state.withLock(\.self) }
    func raise() { state.withLock { $0 = true } }
}

/// The engine's time, with a question before each wait: whether the run is over. Then the engine ends.
private final class Watch: EngineTime {
    struct IsOver: Error {}

    private let time: any EngineTime
    private let question = Mutex<(@Sendable () async -> Bool)?>(nil)

    init(time: any EngineTime) {
        self.time = time
    }

    func ask(_ isOver: @escaping @Sendable () async -> Bool) {
        question.withLock { $0 = isOver }
    }

    var now: Moment { time.now }

    func wait(until elapsed: Duration, tolerance: Duration) async throws {
        if await question.withLock(\.self)?() == true { throw IsOver() }
        try await time.wait(until: elapsed, tolerance: tolerance)
    }
}
