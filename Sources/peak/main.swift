import Foundation
import LanternKit
import LanternTools

func say(_ line: String, to output: FileHandle = .standardOutput) {
    output.write(Data((line + "\n").utf8))
}

/// Makes a peak on this Mac, with a record in a folder of its own that is gone afterwards.
func makeAPeak(loops: Int?) async throws -> PeakReport {
    let files = FileManager.default
    let folder = files.temporaryDirectory.appending(path: "lantern-peak-\(UUID().uuidString)")
    defer { try? files.removeItem(at: folder) }

    let run = Task {
        try await PeakReport.measure(
            .real, loops: Copies(), count: loops, in: folder, say: { say($0) })
    }
    return try await run.value(cancelledBy: [SIGINT, SIGTERM, SIGHUP, SIGQUIT])
}

let arguments = Array(CommandLine.arguments.dropFirst())

// This is one of the loops.
if arguments.first == Copies.argument {
    guard arguments.count == 3, let seconds = Int(arguments[1]), let parent = Int32(arguments[2])
    else { exit(1) }
    BusyLoop.run(for: .seconds(seconds), parent: parent)
    exit(0)
}

let loops = arguments.first.map { Int($0) ?? 0 }
if let loops, !(1...1_000).contains(loops) {
    say(
        "LOOPS is to be a number from 1 to 1000, and it is \"\(arguments[0])\"", to: .standardError)
    exit(1)
}
do {
    let report = try await makeAPeak(loops: loops)
    if report.peak != nil { say(report.text()) }
    if let failure = report.failure {
        say(failure, to: .standardError)
        exit(1)
    }
} catch is CancellationError {
    say("Ended before its time: the loops are stopped.", to: .standardError)
    exit(1)
} catch {
    say("\(error)", to: .standardError)
    exit(1)
}
