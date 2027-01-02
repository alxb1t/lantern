import Foundation
import LanternKit
import Synchronization

extension CostReport {
    /// Nothing can be said: macOS does not tell what this process costs.
    struct NotKnown: Error, CustomStringConvertible {
        let description = "macOS does not say what this process costs"
    }

    /// Runs an engine by itself for so long, with a record in this folder, and gives what that cost. It throws when its
    /// task is cancelled before the end.
    public static func measure(
        _ mac: Mac, for duration: Duration, in folder: URL, time: any EngineTime = SystemTime()
    ) async throws -> CostReport {
        try await measure(mac, for: duration, in: folder, time: time, patience: nil)
    }

    /// For the tests: with another limit for a reading, and with the engine before it runs.
    static func measure(
        _ mac: Mac, for duration: Duration, in folder: URL, time: any EngineTime,
        patience: Duration?, before: (Engine) -> Void = { _ in }
    ) async throws -> CostReport {
        let seen = Seen()
        let start = time.now
        let engine = try Engine(
            mac: seen.watching(mac), folder: folder,
            time: LimitedTime(time: time, end: start.elapsed + duration), patience: patience)
        before(engine)
        let recordAtFirst = try await engine.recordSize
        guard let costBefore = mac.cost.read().value else { throw NotKnown() }

        await engine.run()

        try Task.checkCancellation()
        guard let cost = mac.cost.read().value else { throw NotKnown() }
        return CostReport(
            time: time.now.awake - start.awake,
            cost: Cost(
                own: cost.own - costBefore.own, tools: cost.tools - costBefore.tools,
                mainThread: cost.mainThread - costBefore.mainThread,
                memoryBytes: cost.memoryBytes, mostMemoryBytes: cost.mostMemoryBytes),
            givesWay: await engine.cost?.givesWay, readings: seen.readings,
            recordAtFirst: recordAtFirst, record: try await engine.recordSize)
    }
}

/// A time that ends by itself, as one that a test gives.
private struct LimitedTime: EngineTime {
    struct IsUp: Error {}

    let time: any EngineTime
    let end: Duration

    var now: Moment { time.now }

    func wait(until elapsed: Duration, tolerance: Duration) async throws {
        // The engine began a moment after this time was set, and its last minute ends as much later.
        guard elapsed > end + .seconds(1) else {
            return try await time.wait(until: elapsed, tolerance: tolerance)
        }
        try await time.wait(until: end, tolerance: tolerance)
        throw IsUp()
    }
}

/// Counts what is read of a Mac.
private final class Seen: Sendable {
    private let seen = Mutex(CostReport.Readings())

    var readings: CostReport.Readings { seen.withLock(\.self) }

    /// The same Mac, seen from here. A reading of the services takes both domains, and one of the health all values:
    /// one of each stands for it.
    func watching(_ mac: Mac) -> Mac {
        var mac = mac
        mac.load = watched(mac.load) { seen, load in
            guard let load else { return }
            seen.loads.append(load.oneMinute)
            seen.cores = load.cores
        }
        mac.power = watched(mac.power) { seen, power in
            guard let power else { return }
            if power.isOnMains { seen.onMains += 1 } else { seen.onBattery += 1 }
        }
        mac.processes = watched(mac.processes) { seen, _ in seen.processes += 1 }
        mac.systemServices = watched(mac.systemServices) { seen, _ in seen.services += 1 }
        mac.heat = watched(mac.heat) { seen, _ in seen.health += 1 }
        return mac
    }

    private func watched<Value: Sendable>(
        _ reader: any Reader<Value>,
        _ note: @escaping @Sendable (inout CostReport.Readings, Value?) -> Void
    ) -> any Reader<Value> {
        WatchedReader(reader: reader) { value in self.seen.withLock { note(&$0, value) } }
    }
}

private struct WatchedReader<Value: Sendable>: Reader {
    let reader: any Reader<Value>
    let note: @Sendable (Value?) -> Void

    func read() -> Reading<Value> {
        let reading = reader.read()
        note(reading.value)
        return reading
    }
}
