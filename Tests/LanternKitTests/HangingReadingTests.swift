import Foundation
import LanternPretend
import Testing

@testable import LanternKit

/// A reading that hangs until the test lets go of it, and how often it was asked for.
private struct Hang {
    private let end = DispatchSemaphore(value: 0)
    let asked = Counter()

    func reader<Value>(of type: Value.Type) -> PretendReader<Value> {
        PretendReader {
            asked.add()
            end.wait()
            return nil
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
        // While it hangs it is not asked again: it costs one thread, and no second one.
        #expect(hang.asked.value == 1)

        hang.letGo()
        while hang.asked.value < 2 {
            time.give(.seconds(60))
            await engine.run()
        }
        // The questions it was not asked did not wait in a row.
        #expect(hang.asked.value == 2)
    }
}
