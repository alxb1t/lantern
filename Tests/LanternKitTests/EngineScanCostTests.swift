import Foundation
import LanternPretend
import Synchronization
import Testing

@testable import LanternKit

/// The CPU time of a scan, as a test says it: no real one is used.
private final class PretendCPU: Sendable {
    private let used = Mutex(Duration.zero)

    var value: Duration { used.withLock(\.self) }

    func use(_ time: Duration) { used.withLock { $0 += time } }
}

/// Uses so much CPU time on the first place, and asks whether to go on as often as a walk through some hundred entries
/// does. It can stay there, in the middle of the place.
private struct BusyScanner: FolderScanner {
    let cpu: PretendCPU
    var stays: DispatchSemaphore?
    let arrived = Counter()

    func measure(_ path: String, goesOn: () -> Bool) -> FolderAnswer? {
        guard path.hasSuffix("/.cache") else { return .notFound }
        cpu.use(.seconds(1_000))
        for _ in 0..<Limits.entriesToAClockReading { _ = goesOn() }
        arrived.add()
        stays?.wait()
        return goesOn() ? .notFound : nil
    }

    func projects(in codeFolder: String, goesOn: () -> Bool) -> [DependencyProject]? { [] }

    func isFolder(_ path: String) -> Bool { false }
}

/// An engine that costs next to nothing by itself, with a scan that costs more than a whole day may.
private func trial(_ scanner: BusyScanner, clock: PretendCPU?) async throws -> EngineTrial {
    let cpu = scanner.cpu
    return try await EngineTrial(
        scanClock: { clock?.value ?? .zero },
        changing: {
            $0.folders = scanner
            $0.cost = PretendReader {
                Cost(own: cpu.value, tools: .zero, memoryBytes: 1, mostMemoryBytes: 1)
            }
        })
}

@Test(arguments: [true, false])
func theCPUTimeOfAScanMakesNothingGiveWay(isSaid: Bool) async throws {
    let cpu = PretendCPU()
    let trial = try await trial(BusyScanner(cpu: cpu), clock: isSaid ? cpu : nil)
    await trial.run(for: .seconds(60))
    await trial.engine.scan()
    await trial.engine.settle()

    await trial.run(for: .seconds(1_800))

    // Unless the thread says nothing: then it is the engine's own, as far as anyone can tell.
    #expect(await (trial.engine.cost?.givesWay == nil) == isSaid)
}

/// A place can take long, and the cost is looked at each minute.
@Test(.timeLimit(.minutes(2)))
func aScanSaysWhatItUsedWhileItRuns() async throws {
    let cpu = PretendCPU()
    let stays = DispatchSemaphore(value: 0)
    defer { stays.signal() }
    let scanner = BusyScanner(cpu: cpu, stays: stays)
    let trial = try await trial(scanner, clock: cpu)
    await trial.run(for: .seconds(60))
    await trial.engine.scan()
    while scanner.arrived.value == 0 { try await Task.sleep(for: .milliseconds(1)) }

    trial.time.beforeEachWait {}
    await trial.run(for: .seconds(1_800))

    #expect(await trial.engine.cost != nil)
    #expect(await trial.engine.cost?.givesWay == nil)
}
