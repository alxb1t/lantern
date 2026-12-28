import Foundation
import LanternKit

func say(_ line: String, to output: FileHandle = .standardOutput) {
    output.write(Data((line + "\n").utf8))
}

/// Measures the engine on this Mac, with a record in a folder of its own that is gone afterwards, however it ends.
func measure(minutes: Double) async throws -> CostReport {
    let files = FileManager.default
    let folder = files.temporaryDirectory.appending(path: "lantern-cost-\(UUID().uuidString)")
    defer { try? files.removeItem(at: folder) }

    let run = Task {
        try await CostReport.measure(.real, for: .seconds(minutes * 60), in: folder)
    }
    let signals = [SIGINT, SIGTERM, SIGHUP].map { number in
        // Without this the signal ends the program before its source hears of it.
        signal(number, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: number)
        source.setEventHandler { run.cancel() }
        source.resume()
        return source
    }
    defer { for source in signals { source.cancel() } }
    return try await run.value
}

let given = CommandLine.arguments.dropFirst().first ?? "20"
guard let minutes = Double(given), (0.1...10_000).contains(minutes) else {
    say("MINUTES is to be a number, such as 20, and it is \"\(given)\"", to: .standardError)
    exit(1)
}
say("The engine runs by itself for \(given) min. Ctrl-C ends it, without a result.")
do {
    let report = try await measure(minutes: minutes)
    say(report.text)
    exit(report.isUnderTheLimits ? 0 : 1)
} catch is CancellationError {
    say("Ended before its time: nothing was measured.", to: .standardError)
    exit(1)
} catch {
    say("\(error)", to: .standardError)
    exit(1)
}
