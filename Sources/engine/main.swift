import Foundation
import LanternKit

func say(_ line: String, to output: FileHandle = .standardOutput) {
    output.write(Data((line + "\n").utf8))
}

do {
    let folder = try DataFolder.url()
    let engine = try Engine(mac: .real, folder: folder)
    say("The record is in \(folder.path(percentEncoded: false)). Ctrl-C ends the engine.")

    let changes = await engine.changes()
    let lines = Task {
        for await change in changes {
            switch change {
            case .minute(let minute):
                let stretch = DateInterval(start: minute.start, end: minute.end)
                say(minute.line(try await engine.processes(in: stretch)))
            case .services(let services):
                for service in services where service.state.status != .ok {
                    say(service.line(at: Date()))
                }
            case .health: say(await engine.health.line(at: Date()))
            case .asleep(let stretch): say(stretch.sleepLine())
            case .noData: say("No reading of the load any more")
            case .notRecorded(let reason): say("A row could not be written: \(reason)")
            case .givesWay:
                if let cost = await engine.cost { say(cost.line(at: Date())) }
            case .load, .processes: break
            }
        }
    }
    let run = Task { await engine.run() }
    let signals = [SIGINT, SIGTERM].map { number in
        // Without this the signal ends the program before its source hears of it.
        signal(number, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: number)
        source.setEventHandler { run.cancel() }
        source.resume()
        return source
    }
    await run.value
    lines.cancel()
    for source in signals { source.cancel() }
    say("The engine has ended.")
} catch {
    say("\(error)", to: .standardError)
    exit(1)
}
