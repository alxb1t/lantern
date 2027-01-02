import Foundation
import LanternPretend
import Synchronization
import Testing

@testable import LanternKit
@testable import LanternTools

// MARK: A loop

/// The loop looks each time whether it is to go on: here a look takes one pretend second.
private func looks(
    for duration: Duration, parentGoneAt gone: Int = .max
) -> Int {
    let start = ContinuousClock.now
    var looks = 0
    BusyLoop.run(
        for: duration, parent: 40,
        currentParent: {
            looks += 1
            return looks > gone ? 1 : 40
        },
        now: { start + .seconds(looks) })
    return looks
}

@Test(.timeLimit(.minutes(1)))
func aLoopEndsByItselfAfterItsTime() {
    #expect(looks(for: .seconds(240)) == 240)
}

@Test(.timeLimit(.minutes(1)))
func aLoopEndsAtOnceWhenItsParentIsGone() {
    #expect(looks(for: .seconds(240), parentGoneAt: 7) == 8)
}

// MARK: The whole run, on a pretend Mac

/// Loops that are not there: they are noted, and the pretend Mac reads whether they run.
private final class PretendLoops: BusyLoops {
    struct State {
        var count = 0
        var duration = Duration.zero
        var stops = 0
    }
    private let state = Mutex(State())
    let failsToStart: Bool

    init(failsToStart: Bool = false) {
        self.failsToStart = failsToStart
    }

    var count: Int { state.withLock(\.count) }
    var duration: Duration { state.withLock(\.duration) }
    var stops: Int { state.withLock(\.stops) }

    func start(_ count: Int, for duration: Duration) throws {
        state.withLock {
            $0.count = count
            $0.duration = duration
        }
        if failsToStart { throw CocoaError(.executableLoad) }
    }

    func stop() {
        state.withLock { $0.stops += 1 }
    }
}

/// What the load over one minute is after so many seconds, as macOS keeps it, on a Mac where so much else runs and
/// `loops` busy loops run for four minutes from the start: it climbs towards their number by `1 - e^(-t/60)`, and
/// falls from there in the same way.
private func climbing(_ loops: Int, beside: Double, at seconds: Double) -> Double {
    let climbed = Double(loops) * (1 - exp(-min(seconds, 240) / 60))
    return beside + climbed * exp(-max(seconds - 240, 0) / 60)
}

/// A pretend Mac of 10 cores on which the loops run for their four minutes. The load lags behind them.
private struct PeakTrial {
    let time = PretendTime()
    let loops: PretendLoops
    let folder: TemporaryFolder

    init(loops: PretendLoops = PretendLoops()) throws {
        self.loops = loops
        folder = try TemporaryFolder()
    }

    func run(
        load: (@Sendable (Duration) -> Double)? = nil,
        processes: (@Sendable (Duration) -> [RunningProcess])? = nil, count: Int? = nil,
        power: (@Sendable (Duration) -> Power?)? = nil, beside: Double = 2,
        say: (String) -> Void = { _ in }
    ) async throws -> PeakReport {
        time.give(.seconds(7_200))
        var mac = Mac.pretend()
        let (loops, time) = (loops, time)
        mac.load = PretendReader {
            let seconds = time.now.elapsed / .seconds(1)
            let usual = climbing(loops.count, beside: beside, at: seconds)
            return Load(
                oneMinute: load?(time.now.elapsed) ?? usual, fiveMinutes: 1, fifteenMinutes: 1,
                cores: 10)
        }
        mac.processes = PretendReader {
            processes?(time.now.elapsed) ?? Self.programs().running(at: time.now.elapsed)
        }
        if let power { mac.power = PretendReader { power(time.now.elapsed) } }
        return try await PeakReport.measure(
            mac, loops: loops, count: count, in: folder.url, time: time, patience: .seconds(60),
            say: say,
            before: { engine in
                // The services and the health are read beside the rest, and the time stands still for them.
                time.beforeEachWait { [weak engine] in await engine?.settle() }
            })
    }

    /// The program `peak` with the 163 loops that it starts on 10 cores, started from a terminal.
    static func programs(peakCores: Double = 10.0 / 163) -> [PretendProgram] {
        let path = "/opt/acme/lantern/.build/release/peak"
        let life = Duration.zero..<Duration.seconds(240)
        return [
            PretendProgram(
                id: 40, path: "/Applications/Shuttle.app/Contents/MacOS/Shuttle", cores: 0.05),
            PretendProgram(id: 41, parent: 40, path: path, cores: 0.001),
        ]
            + (0..<163).map {
                PretendProgram(id: 100 + $0, parent: 41, path: path, cores: peakCores, life: life)
            }
    }
}

/// On an idle Mac, and beside a load of 4 and of 8.
@Test(arguments: [0.0, 4, 8])
func anOverloadOfFourMinutesEndsWithOnePeakAndPeakFirstInItsList(beside: Double) async throws {
    let trial = try PeakTrial()

    let report = try await trial.run(beside: beside)

    #expect(trial.loops.count == 163)
    #expect(trial.loops.duration == .seconds(240))
    #expect(trial.loops.stops > 0)
    let peak = try #require(report.peak)
    #expect(!peak.goesOn)
    // As high as the loops have lifted it when they end, after four minutes of climbing.
    #expect((beside + 155...beside + 163).contains(peak.load))
    #expect(peak.stretch.duration >= 120)
    #expect(report.processes.map(\.name) == ["peak", "Shuttle"])
    #expect(report.processes.first?.app == "Shuttle")
    #expect(report.failure == nil)
    // About 10 minutes: the loops, a minute for the load to fall, and five below the limit.
    #expect((.seconds(540) ... .seconds(720)).contains(trial.time.now.elapsed))
}

/// The loops and the words come from the limit of the overload (plan 10, row 9).
@Test func theLoopsAreAQuarterMoreThanTheLimitOfTheOverload() async throws {
    #expect(PeakReport.usualLoops(cores: 10) == 163)
    #expect(PeakReport.usualLoops(cores: 8) == 130)
    #expect(PeakReport.usualLoops(cores: 4) == 65)
    let trial = try PeakTrial()
    var said: [String] = []

    _ = try await trial.run(say: { said.append($0) })

    #expect(trial.loops.count == PeakReport.usualLoops(cores: 10))
    #expect(said.first?.contains("on a Mac with 10 cores, overloaded above 130,") == true)
}

@Test func aLoadThatNeverPassesTheLimitEndsWithAnErrorThatSaysSo() async throws {
    let trial = try PeakTrial()

    let report = try await trial.run(load: { _ in 129 }, count: 20)

    #expect(trial.loops.count == 20)
    #expect(report.peak == nil)
    let failure = try #require(report.failure)
    #expect(failure.contains("No peak came: the load is to be above 130 for"))
    #expect(failure.contains("make peak LOOPS=163"))
    #expect((.seconds(540) ... .seconds(600)).contains(trial.time.now.elapsed))
}

/// The count that a red run names leads to a peak on an idle Mac, also after a run with too few.
@Test(arguments: [20, 134])
func theAdvisedCountOfLoopsMakesAPeak(tooFew: Int) async throws {
    let red = try await PeakTrial().run(count: tooFew, beside: 0)
    #expect(red.peak == nil)
    let advice = try #require(red.failure?.split(separator: "=").last.flatMap { Int($0) })

    let report = try await PeakTrial().run(count: advice, beside: 0)

    #expect(report.failure == nil)
}

/// With more than it starts by itself, the next that it names is higher again.
@Test func afterMoreLoopsThanTheUsualStillMoreAreAdvised() async throws {
    let trial = try PeakTrial()

    let report = try await trial.run(load: { _ in 129 }, count: 170)

    #expect(try #require(report.failure).contains("make peak LOOPS=180"))
}

@Test func aMacThatStaysOverloadedIsNotWaitedForWithoutEnd() async throws {
    let trial = try PeakTrial()

    let report = try await trial.run(load: { _ in 250 })

    #expect(report.peak?.goesOn == true)
    #expect(try #require(report.failure).contains("after 30 min"))
    #expect((.seconds(1_800) ... .seconds(1_900)).contains(trial.time.now.elapsed))
    #expect(trial.loops.stops > 0)
}

@Test func anotherProcessThatIsHeavierThanPeakMakesItRed() async throws {
    let trial = try PeakTrial()
    let programs =
        PeakTrial.programs(peakCores: 1.4 / 163) + [
            PretendProgram(id: 50, path: "/opt/acme/bin/weaver", cores: 6)
        ]

    let report = try await trial.run(processes: { programs.running(at: $0) })

    #expect(try #require(report.failure).contains("weaver"))
}

@Test func loopsThatDoNotStartLeaveNoneBehind() async throws {
    let trial = try PeakTrial(loops: PretendLoops(failsToStart: true))

    await #expect(throws: CocoaError.self) { _ = try await trial.run() }

    #expect(trial.loops.stops > 0)
}

@Test(.timeLimit(.minutes(2))) func aRunThatIsEndedStopsItsLoopsAtOnce() async throws {
    let trial = try PeakTrial()
    let run = Mutex<Task<PeakReport, any Error>?>(nil)
    let task = run.withLock { run in
        let task = Task {
            try await trial.run(load: { time in
                // Somebody presses Ctrl-C in the second minute.
                if time >= .seconds(60) { stop() }
                return 2
            })
        }
        run = task
        return task
    }
    @Sendable func stop() { run.withLock { $0?.cancel() } }

    await #expect(throws: CancellationError.self) { _ = try await task.value }

    #expect(trial.time.now.elapsed < .seconds(240))
    #expect(trial.loops.stops > 0)
}

private let onBattery = Power(isOnMains: false, charge: 80)
private let onMains = Power(isOnMains: true, charge: 80)

@Test func onBatteryItDoesNotStart() async throws {
    let trial = try PeakTrial()
    var said: [String] = []

    let error = await #expect(throws: PeakReport.OnBattery.self) {
        _ = try await trial.run(power: { _ in onBattery }, say: { said.append($0) })
    }

    #expect("\(try #require(error))".contains("needs mains power"))
    #expect(trial.loops.count == 0)
    #expect(said.isEmpty)
}

@Test func aMacThatDoesNotSayHowItIsPoweredGoesOn() async throws {
    let trial = try PeakTrial()

    let report = try await trial.run(power: { _ in nil })

    #expect(report.failure == nil)
}

@Test func withThePlugPulledInTheRunMoreLoopsAreNotAdvised() async throws {
    let trial = try PeakTrial()

    let report = try await trial.run(
        load: { _ in 70 }, power: { $0 < .seconds(60) ? onMains : onBattery })

    let failure = try #require(report.failure)
    #expect(failure.contains("on battery"))
    #expect(!failure.contains("LOOPS"))
}

@Test func twoPeaksInTheRecordMakeItRed() async throws {
    let trial = try PeakTrial()

    // Over for more than five minutes between the two.
    let report = try await trial.run(load: { time in
        let seconds = time / .seconds(1)
        return (30..<200).contains(seconds) || (510..<660).contains(seconds) ? 140 : 2
    })

    #expect(try #require(report.failure).contains("2 peaks"))
}

@Test func theReportSaysThePeakAndItsProcesses() {
    let start = Date(timeIntervalSince1970: 1_798_714_800)
    let report = PeakReport(
        peak: Peak(
            stretch: DateInterval(start: start, duration: 440), load: 14.25, cores: 10,
            goesOn: false),
        processes: [
            ProcessUse(
                name: "peak", app: "Shuttle", cpuTime: .seconds(594), over: .seconds(60),
                residentBytes: 58_720_256),
            ProcessUse(
                name: "loomd", app: nil, cpuTime: .seconds(3), over: .seconds(60),
                residentBytes: 1_048_576),
        ], loops: 14, cores: 10, highestLoad: 14.25)

    #expect(
        report.text(timeZone: .gmt) == """
            Peak, 11:00:00 to 11:07:20, 7 min 20 s, highest load 14.2 on 10 cores
              name   App       CPU  Memory
              peak   Shuttle  990%   56 MB
              loomd  -          5%    1 MB
            """)
}
