import Foundation
import Testing

@testable import LanternKit

@Test func aToolGetsItsArgumentsAsTheyAreWithoutAShell() throws {
    let tools = try StandInTools(.launchctl, script: #"printf '%s\n' "$@""#)
    let label = "com.acme.loom $(id) ; * 'x'"

    let outcome = tools.runner().run(.launchctlPrint(.user(501), label: label))

    #expect(outcome == .output("print\ngui/501/\(label)\n"))
}

@Test func aToolWritesInOneLanguageWhateverTheMacIsSetTo() throws {
    let tools = try StandInTools(.ps, script: #"echo "$LC_ALL""#)

    #expect(tools.runner().run(.ps) == .output("en_US.UTF-8\n"))
}

@Test func moreThanAPipeHoldsArrivesWhole() throws {
    let tools = try StandInTools(
        .systemProfiler,
        script: """
            i=0
            while [ $i -lt 20000 ]; do echo "a line of the long answer"; i=$((i + 1)); done
            """)

    let outcome = tools.runner().run(.systemProfiler(.battery))

    #expect(outcome.output?.utf8.count == 20_000 * 26)
}

@Test(arguments: [("echo half; exit 113", Int32(113)), ("kill -9 $$", -9)])
func aToolThatFailsSaysHow(script: String, code: Int32) throws {
    let tools = try StandInTools(.launchctl, script: script)

    #expect(tools.runner().run(.launchctlPrint(.system)) == .failed(code))
}

@Test func aToolThatIsNotThereIsNotStarted() throws {
    let tools = try StandInTools(.ps, script: "")

    #expect(tools.runner().run(.launchctlPrint(.system)) == .notStarted)
}

@Test func aToolHasTwoSeconds() {
    #expect(SystemToolRunner().limit == .seconds(2))
}

@Test(
    .timeLimit(.minutes(2)),
    arguments: [
        "trap '' TERM INT HUP; while :; do sleep 1; done",
        "trap '' TERM PIPE; while :; do echo 'more than a pipe holds'; done",
        "exec >&-; while :; do sleep 1; done",
        "sleep 1000 & exit 0",
        "sleep 1000 & wait",
    ])
func aLateToolIsStoppedWithAllThatItStarted(script: String) async throws {
    // The stand-in and all that it starts hold this pipe open: it ends when the last of them has ended.
    let pipe = FileManager.default.temporaryDirectory
        .appending(path: "lantern-alive-\(UUID().uuidString)").path
    try #require(mkfifo(pipe, 0o600) == 0)
    defer { unlink(pipe) }
    let reading = open(pipe, O_RDONLY | O_NONBLOCK)
    try #require(reading >= 0)
    defer { close(reading) }
    let tools = try StandInTools(.ps, script: "exec 9>'\(pipe)'; echo up >&9\n\(script)")

    var limit = Duration.milliseconds(250)
    var wasUp = false
    // A slow machine may take longer than the limit to start the stand-in: then it gets more.
    while !wasUp {
        limit *= 2
        let clock = SuspendingClock()
        let start = clock.now
        try #require(tools.runner(limit: limit).run(.ps) == .late)
        #expect(start.duration(to: clock.now) >= limit)

        var buffer = [UInt8](repeating: 0, count: 16)
        while true {
            let count = read(reading, &buffer, buffer.count)
            if count == 0 { break }
            if count > 0 { wasUp = true }
            if count < 0 { try await Task.sleep(for: .milliseconds(10)) }
        }
    }
}
