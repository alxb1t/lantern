import Foundation
import LanternKit
import LanternTools

func say(_ line: String, to output: FileHandle = .standardOutput) {
    output.write(Data((line + "\n").utf8))
}

do {
    let folder = try DataFolder.url()
    let engine = try Engine(mac: .real, folder: folder)
    say("The record is in \(folder.path(percentEncoded: false)). Ctrl-C ends the engine.")

    let changes = await engine.changes()
    // It never throws: it would end in silence, and the engine go on.
    let lines = Task<Void, Never> {
        // The start of the last full scan that was there: a line is for each new one.
        var scanned = await engine.diskState.last?.start
        for await change in changes {
            switch change {
            case .minute(let minute):
                let stretch = DateInterval(start: minute.start, end: minute.end)
                do {
                    say(minute.line(try await engine.processes(in: stretch)))
                } catch {
                    say("The processes of a row could not be read: \(error)")
                }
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
            case .scan:
                let disk = await engine.diskState
                if disk.progress == nil, let scan = disk.last, scan.start != scanned {
                    scanned = scan.start
                    say(scan.line())
                }
            case .load, .processes, .power, .disk: break
            }
        }
    }
    let run = Task { await engine.run() }
    try await run.value(cancelledBy: [SIGINT, SIGTERM])
    lines.cancel()
    say("The engine has ended.")
} catch {
    say("\(error)", to: .standardError)
    exit(1)
}
