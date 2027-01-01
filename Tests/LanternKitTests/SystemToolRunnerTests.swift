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

/// A service's own definition decides how long its print is: what one tool may write has a limit too.
@Test(arguments: [(Limits.mostToolOutput, false), (Limits.mostToolOutput + 1, true)])
func aToolMayWriteSoMuchAndNotMore(bytes: Int, isTooMuch: Bool) throws {
    let tools = try StandInTools(.launchctl, script: "head -c \(bytes) /dev/zero")

    let outcome = tools.runner().run(.launchctlPrint(.system))

    #expect((outcome == .late) == isTooMuch)
    #expect(outcome.output?.utf8.count == (isTooMuch ? nil : bytes))
}

/// It is stopped at once, not when its time is up: the runner's limit is a minute here, and the tool never ends.
@Test(.timeLimit(.minutes(2)))
func aToolThatWritesWithoutEndIsNoOutputBeforeItsTimeIsUp() throws {
    let tools = try StandInTools(.ps, script: "exec /usr/bin/yes 'a line without end'")
    let limit = Duration.seconds(60)
    let clock = SuspendingClock()
    let start = clock.now

    #expect(tools.runner(limit: limit).run(.ps) == .late)

    #expect(start.duration(to: clock.now) < limit)
}

/// The app ignores SIGINT and SIGTERM for its whole process, and what is ignored stays ignored in a program that it
/// starts. A tool starts with every signal at its default. SIGUSR1 stands for them here: nothing else in the run
/// uses it.
@Test func aToolEndsByASignalThatItsStarterIgnores() throws {
    let before = signal(SIGUSR1, SIG_IGN)
    defer { signal(SIGUSR1, before) }
    let tools = try StandInTools(.ps, script: "kill -USR1 $$; echo lived")

    #expect(tools.runner().run(.ps) == .failed(-SIGUSR1))
}

/// The mask of the thread that starts a tool is not the tool's: it starts with no signal held back.
@Test func aToolStartsWithNoSignalHeldBack() throws {
    var held = sigset_t()
    var before = sigset_t()
    sigemptyset(&held)
    sigaddset(&held, SIGUSR2)
    pthread_sigmask(SIG_BLOCK, &held, &before)
    defer { pthread_sigmask(SIG_SETMASK, &before, nil) }
    let tools = try StandInTools(.ps, script: "kill -USR2 $$; echo lived")

    #expect(tools.runner().run(.ps) == .failed(-SIGUSR2))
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

@Test func theRunnerGivesEachToolItsOwnTime() {
    for tool in [SystemTool.ps, .launchctlPrint(.system), .systemProfiler(.battery)] {
        #expect(SystemToolRunner().limit(of: tool) == tool.limit)
    }
}

/// With the limits of the app: `system_profiler` is heard after 5 seconds.
@Test(.timeLimit(.minutes(2)))
func aSlowSystemInformationIsHeard() throws {
    let tools = try StandInTools(.systemProfiler, script: "sleep 5; echo heard")

    #expect(
        tools.runnerWithTheLimitsOfTheApp().run(.systemProfiler(.battery)) == .output("heard\n"))
}

/// The same script in the place of `ps` or `launchctl` is stopped, after their 2 seconds.
@Test(
    .timeLimit(.minutes(2)),
    arguments: [
        (SystemTool.Program.ps, SystemTool.ps),
        (.launchctl, .launchctlPrint(.system)),
    ])
func theOtherToolsAreStoppedAfterTwoSeconds(program: SystemTool.Program, tool: SystemTool) throws {
    let tools = try StandInTools(program, script: "sleep 5; echo heard")

    #expect(tools.runnerWithTheLimitsOfTheApp().run(tool) == .late)
}

/// A tool that has ended stays in the system's list until the one who started it asks for its end. An app that
/// is always on would leave one more there with each tool that it stops.
@Test(.timeLimit(.minutes(2)))
func aStoppedToolIsLetGoOfWhenTheNextOneStarts() async throws {
    let file = FileManager.default.temporaryDirectory
        .appending(path: "lantern-stopped-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: file) }
    let late = try StandInTools(
        .ps, script: "echo $$ > '\(file.path)'; while :; do sleep 1; done")
    let next = try StandInTools(.launchctl, script: "")

    var limit = Duration.milliseconds(250)
    var id: pid_t?
    // A slow machine may take longer than the limit to start the stand-in: then it gets more.
    while id == nil {
        limit *= 2
        try #require(late.runner(limit: limit).run(.ps) == .late)
        let written = try? String(contentsOf: file, encoding: .utf8)
        id = written.flatMap { pid_t($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
    }

    // The signal 0 does nothing, and finds each that is still in the list.
    while let id, kill(id, 0) == 0 {
        try #require(next.runner().run(.launchctlPrint(.system)) == .output(""))
        try await Task.sleep(for: .milliseconds(10))
    }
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

extension StandInTools {
    /// The real runner, with these tools, each with the time that the app gives it.
    fileprivate func runnerWithTheLimitsOfTheApp() -> SystemToolRunner {
        SystemToolRunner(toolsUnder: root.url.path, limit: nil)
    }
}
