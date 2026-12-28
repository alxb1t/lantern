import Foundation
import LanternPretend
import Testing

@testable import LanternKit

/// A reading that hangs until the test lets go of it, and how often it was asked for.
private struct Hang {
    private let end = DispatchSemaphore(value: 0)
    let asked = Counter()

    /// It gives this value the first time, and hangs after that.
    func reader<Value>(of type: Value.Type, after first: Value? = nil) -> PretendReader<Value> {
        PretendReader {
            asked.add()
            if let first, asked.value == 1 { return first }
            end.wait()
            return first
        }
    }

    func letGo() {
        for _ in 0..<100 { end.signal() }
    }
}

private enum Hanging: CaseIterable {
    case power, processes
}

/// A reading inside the process has no time limit, and one that never ends cannot be stopped.
@Test(.timeLimit(.minutes(2)), arguments: Hanging.allCases)
private func aReadingThatHangsHoldsUpNoOther(hanging: Hanging) async throws {
    var patience = Duration.milliseconds(250)
    var rows = 0
    // On a slow machine the load may come later than the limit too: then all get more.
    while rows < 3 {
        patience *= 2
        let hang = Hang()
        defer { hang.letGo() }
        var mac = Mac.pretend()
        switch hanging {
        case .power: mac.power = hang.reader(of: Power.self)
        case .processes: mac.processes = hang.reader(of: [RunningProcess].self)
        }
        let time = PretendTime()
        let folder = try TemporaryFolder()
        let engine = try Engine(mac: mac, folder: folder.url, time: time, patience: patience)

        time.give(.seconds(180))
        await engine.run()

        rows = try await engine.minutes(over: .hour).count
        // While it hangs it is not asked again: it costs one thread, and no second one. On a slow machine even the first
        // question may still be on its way.
        #expect(hang.asked.value <= 1)

        hang.letGo()
        while hang.asked.value < 2 {
            time.give(.seconds(60))
            await engine.run()
        }
        // The questions it was not asked did not wait in a row.
        #expect(hang.asked.value == 2)
    }
}

/// Then no reading comes that could say so: the engine wakes up for it.
@Test(.timeLimit(.minutes(2)))
func aLoadThatHangsIsNoData() async throws {
    var patience = Duration.milliseconds(250)
    var told: [Engine.Change] = []
    // On a slow machine the first load may come later than the limit too: then it gets more.
    while told.isEmpty {
        patience *= 2
        let hang = Hang()
        defer { hang.letGo() }
        var mac = Mac.pretend()
        mac.load = hang.reader(of: Load.self, after: .pretend)
        let time = PretendTime()
        let folder = try TemporaryFolder()
        let engine = try Engine(mac: mac, folder: folder.url, time: time, patience: patience)
        let changes = await engine.changes()

        time.give(.seconds(180))
        await engine.run()

        #expect(await engine.now == nil)
        let listener = Task { await changes.reduce(into: []) { $0.append($1) } }
        listener.cancel()
        told = await listener.value.filter { $0 == .load || $0 == .noData }
        #expect(told == [.load, .noData] || told.isEmpty)

        hang.letGo()
        while await engine.now == nil {
            time.give(.seconds(60))
            await engine.run()
        }
    }
}
