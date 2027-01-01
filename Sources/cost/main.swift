import Foundation
import LanternKit
import LanternTools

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
    return try await run.value(cancelledBy: [SIGINT, SIGTERM, SIGHUP])
}

/// Says that the app is gone.
struct AppEnded: Error, CustomStringConvertible {
    let description = "The app has ended before its time: nothing was measured."
}

/// Measures the app that runs under this number, from its start until it is so old.
func measureApp(_ process: Int32, minutes: Double, hasWindow: Bool) async throws -> AppCostReport {
    let run = Task {
        while true {
            guard let usage = ProcessUsageReader().read(process) else { throw AppEnded() }
            let left = .seconds(minutes * 60) - usage.age
            if left <= .zero { return AppCostReport(usage, hasWindow: hasWindow) }
            try await Task.sleep(for: min(left, .seconds(5)))
        }
    }
    return try await run.value(cancelledBy: [SIGINT, SIGTERM, SIGHUP])
}

// `cost [MINUTES]` measures the engine, and `cost --process NUMBER [--window] [MINUTES]` an app that runs, with
// `--window` one whose window is open.
var arguments = Array(CommandLine.arguments.dropFirst())
var app: Int32?
var hasWindow = false
if arguments.first == "--process" {
    guard arguments.count > 1, let number = Int32(arguments[1]), number > 0 else {
        say("--process is to be followed by the number of a process", to: .standardError)
        exit(1)
    }
    app = number
    arguments.removeFirst(2)
    if arguments.first == "--window" {
        hasWindow = true
        arguments.removeFirst()
    }
}
let given = arguments.first ?? "20"
guard let minutes = Double(given), (0.1...10_000).contains(minutes) else {
    say("MINUTES is to be a number, such as 20, and it is \"\(given)\"", to: .standardError)
    exit(1)
}
let what = app == nil ? "engine" : "app"
say("The \(what) runs by itself for \(given) min. Ctrl-C ends it, without a result.")
do {
    let text: String
    let isUnderTheLimits: Bool
    if let app {
        let report = try await measureApp(app, minutes: minutes, hasWindow: hasWindow)
        (text, isUnderTheLimits) = (report.text, report.isUnderTheLimits)
    } else {
        let report = try await measure(minutes: minutes)
        (text, isUnderTheLimits) = (report.text, report.isUnderTheLimits)
    }
    say(text)
    exit(isUnderTheLimits ? 0 : 1)
} catch is CancellationError {
    say("Ended before its time: nothing was measured.", to: .standardError)
    exit(1)
} catch {
    say("\(error)", to: .standardError)
    exit(1)
}
