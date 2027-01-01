import Foundation
import LanternPretend
import Synchronization

@testable import LanternKit

/// An engine on a pretend Mac, with a data folder and a time of its own.
struct EngineTrial {
    let time: PretendTime
    let folder: TemporaryFolder
    let engine: Engine

    /// The load, the processes and the power are asked for with the time since the trial began, and `changing` puts
    /// other readers in the place of the rest. The record may have `mostPages`: then it is as on a full disk. Without a folder and a time it begins anew; with those of another trial
    /// it goes on after it: it waits until the engine that was there is gone.
    init(
        in folder: TemporaryFolder? = nil, time: PretendTime = PretendTime(),
        load: @escaping @Sendable (Duration) -> Double? = { _ in 1 },
        onMains: @escaping @Sendable (Duration) -> Bool = { _ in true },
        processes: @escaping @Sendable (Duration) -> [RunningProcess]? = { _ in nil },
        mostPages: Int? = nil,
        scanClock: @escaping @Sendable () -> Duration = { ScanThread.cpuTime },
        patience: Duration = .seconds(60),
        changing: (inout Mac) -> Void = { _ in }
    ) async throws {
        try await folder?.engineIsGone()
        var mac = Mac.pretend()
        mac.load = PretendReader {
            load(time.now.elapsed).map {
                Load(oneMinute: $0, fiveMinutes: 1, fifteenMinutes: 1, cores: 10)
            }
        }
        mac.power = PretendReader { Power(isOnMains: onMains(time.now.elapsed), charge: 70) }
        mac.processes = PretendReader { processes(time.now.elapsed) }
        changing(&mac)
        self.time = time
        self.folder = try folder ?? TemporaryFolder()
        // A minute is for a slow machine: no answer is missed for its lateness here, unless a test asks for that.
        engine = try Engine(
            mac: mac, folder: self.folder.url, time: time, patience: patience,
            mostPages: mostPages, timeZone: .gmt, scanClock: scanClock)
        self.folder.engine = engine
        // The services and the health are read beside the rest. The pretend time stands still for them.
        time.beforeEachWait { [weak engine] in await engine?.settle() }
    }

    /// Runs the engine for so long, by the pretend time.
    func run(for duration: Duration) async {
        time.give(duration)
        await engine.run()
    }

    /// The same, and gives what the engine told of in that time: the last 64 changes of it.
    func told(in duration: Duration) async -> [Engine.Change] {
        let changes = await engine.changes()
        await run(for: duration)
        return await changes.untilNow()
    }

    /// All that is in the record.
    func minutes() async throws -> [Minute] {
        try await engine.minutes(in: everything)
    }

    /// The processes of all that is in the record.
    func processes() async throws -> [ProcessUse] {
        try await engine.processes(in: everything)
    }

    /// The time of the trial in seconds since the pretend time began, for a row of the record.
    func seconds(of minute: Minute) -> ClosedRange<Double> {
        seconds(of: DateInterval(start: minute.start, end: minute.end))
    }

    /// The same for any stretch.
    func seconds(of stretch: DateInterval) -> ClosedRange<Double> {
        let start = time.now.date - time.now.elapsed / .seconds(1)
        return stretch.start.timeIntervalSince(start)...stretch.end.timeIntervalSince(start)
    }

    private var everything: DateInterval { DateInterval(start: .distantPast, end: .distantFuture) }
}

extension AsyncStream<Engine.Change> {
    /// All that was told by now. It ends the stream.
    func untilNow() async -> [Engine.Change] {
        // One that is cancelled still gets what was told before.
        let listener = Task { await reduce(into: []) { $0.append($1) } }
        listener.cancel()
        return await listener.value
    }
}

/// Processes with other names each minute: the record soon needs much room for them.
func manyNames(at time: Duration) -> [RunningProcess] {
    (0..<15).map {
        let name = "loom-\(Int(time / .seconds(60)))-\($0)"
        return PretendProgram(id: Int32($0 + 20), path: "/opt/acme/bin/\(name)", cores: 0.1)
    }.running(at: time)
}

/// Counts what happens on other threads.
final class Counter: Sendable {
    private let count = Mutex(0)
    var value: Int { count.withLock(\.self) }
    func add() { count.withLock { $0 += 1 } }
}

/// When a reader was asked, in seconds since the trial began.
final class Times: Sendable {
    private let times = Mutex<[Double]>([])

    func add(_ time: Duration) { times.withLock { $0.append(time / .seconds(1)) } }

    /// Those since the last time that this was asked for.
    func take() -> [Double] {
        times.withLock { times in
            defer { times = [] }
            return times
        }
    }
}
