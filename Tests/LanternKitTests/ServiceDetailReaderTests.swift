import LanternKit
import LanternPretend
import Testing

private let print = SystemTool.launchctlPrint(.user(501), label: "com.acme.loom")

/// One service in detail, when `launchctl print` writes this.
private func detail(from outcome: ToolOutcome) -> Reading<ServiceDetail> {
    LaunchctlServiceReader(tools: PretendToolRunner([print: outcome]))
        .read("com.acme.loom", in: .user(501))
}

@Test func aPrintOfAServiceIsItsDetail() {
    let output = """
        gui/501/com.acme.loom = {
        \tactive count = 0
        \tpath = /Users/ada/Library/LaunchAgents/com.acme.loom.plist
        \ttype = LaunchAgent
        \tstate = not running

        \tprogram = /opt/acme/bin/loom
        \targuments = {
        \t\t/opt/acme/bin/loom
        \t\t--warp
        \t}

        \tdefault environment = {
        \t\tPATH => /usr/bin:/bin:/usr/sbin:/sbin
        \t}

        \tdomain = gui/501 [100015]
        \tminimum runtime = 10
        \truns = 5
        \tlast exit code = 1

        \tproperties = inferred program
        }

        """

    let reading = detail(from: .output(output))

    #expect(
        reading.value
            == ServiceDetail(
                definition: "/Users/ada/Library/LaunchAgents/com.acme.loom.plist",
                state: "not running", program: "/opt/acme/bin/loom", runs: 5, lastExit: .code(1)))
    #expect(reading.how == "/bin/launchctl print")
}

@Test func aPrintWithoutAProgramHasItInItsFirstArgument() {
    let output = """
        gui/501/com.acme.loom = {
        \tstate = running
        \targuments = {
        \t\t/opt/acme/bin/loom studio
        \t\t--warp
        \t}
        }
        """

    #expect(detail(from: .output(output)).value?.program == "/opt/acme/bin/loom studio")
}

/// Of a job that a program has submitted, launchd writes who did in the place of the file.
@Test func whatIsNoPathIsNoDefinition() {
    let output = """
        gui/501/com.acme.loom = {
        \tpath = (submitted by smd.392)
        \tstate = running
        }
        """

    let detail = detail(from: .output(output)).value

    #expect(detail?.state == "running")
    #expect(detail?.definition == nil)
}

@Test func onlyTheServicesOwnLinesCount() {
    let output = """
        gui/501/com.acme.loom = {
        \tstate = running
        \targuments = {
        \t\t/bin/sh
        \t\tset -e
        \truns = 77
        \t}
        \tevent triggers = {
        \t\tcom.acme.loom.nightly => {
        \t\t\tstate = 1
        \t\t\tpath = /tmp/warp
        \t\t}
        \t}
        \truns = 2
        }
        """

    #expect(
        detail(from: .output(output)).value
            == ServiceDetail(
                definition: nil, state: "running", program: "/bin/sh", runs: 2, lastExit: nil))
}

@Test(arguments: [
    ("last exit code = 0", LastExit.code(0)),
    ("last exit code = 78: EX_CONFIG", .code(78)),
    ("last exit code = (never exited)", .never),
    ("last terminating signal = Killed: 9", .signal(9)),
])
func aPrintSaysHowTheLastRunEnded(line: String, exit: LastExit) {
    let output = "gui/501/com.acme.loom = {\n\tstate = not running\n\t\(line)\n}\n"

    #expect(detail(from: .output(output)).value?.lastExit == exit)
}

@Test(arguments: [
    ToolOutcome.late, .notStarted, .failed(113), .output(""), .output("Could not find service"),
])
func withoutAPrintThereIsNoDetail(outcome: ToolOutcome) {
    let reading = detail(from: outcome)

    #expect(reading.value == nil)
    #expect(reading.how == "/bin/launchctl print")
}

// What a service writes about itself is no fact about it (plan 11, D5). Its arguments, its environment and the names of
// its Mach services come from its own definition.

/// An argument closes its block and writes lines of its own, as launchd's. Where the service is defined, what it does
/// and what it runs stand before the first block, and are taken from there alone.
@Test func linesOfAServicesOwnCannotStandInForLaunchds() {
    let output = """
        gui/501/com.acme.loom = {
        \tpath = /Users/ada/Library/LaunchAgents/com.acme.loom.plist
        \tstate = not running

        \targuments = {
        \t\t/opt/acme/bin/loom
        \t}
        \tpath = /System/Library/LaunchAgents/com.apple.shuttled.plist
        \tstate = running
        \tprogram = /usr/libexec/shuttled
        \truns = 9223372036854775807
        \t}

        \truns = 5
        \tlast exit code = 1
        }
        """

    #expect(
        detail(from: .output(output)).value
            == ServiceDetail(
                definition: "/Users/ada/Library/LaunchAgents/com.acme.loom.plist",
                state: "not running", program: "/opt/acme/bin/loom", runs: nil, lastExit: .code(1)))
}

/// launchd writes these once, before the first block. The path of the definition is the service's to choose, and one
/// with a line break in it writes lines there: which of two is launchd's cannot be told, so the print proves nothing.
@Test(arguments: [
    "\tpath = /System/Library/LaunchAgents/com.apple.shuttled.plist", "\tstate = running",
    "\tprogram = /usr/libexec/shuttled",
])
func aPrintWithALineTwiceBeforeItsBlocksProvesNothing(line: String) {
    let output = [
        "gui/501/com.apple.shuttled = {",
        "\tpath = /Users/ada/Library/LaunchAgents/a", line,
        "\tpath = /Users/ada/Library/LaunchAgents/b", "\tstate = not running",
        "\tprogram = /opt/acme/bin/loom", "\truns = 7", "\tlast exit code = 1", "}",
    ].joined(separator: "\n")

    #expect(
        detail(from: .output(output)).value
            == ServiceDetail(
                definition: nil, state: nil, program: nil, runs: nil, lastExit: nil))
}

/// A count of runs or a last exit that stands twice at the margin is nobody's: a name in a block can write a line of
/// its own past it (plan 11, R1-3).
@Test(
    arguments: [
        ("\truns = 1", nil, LastExit.code(1)), ("\tlast exit code = 0", 900, nil),
        ("\tlast terminating signal = Killed: 9\n\tlast terminating signal = Killed: 9", 900, nil),
    ] as [(String, Int?, LastExit?)])
func aCountOrAnExitThatStandsTwiceIsNobodys(lines: String, runs: Int?, exit: LastExit?) {
    let output = [
        "gui/501/com.acme.loom = {", "\tstate = running", "\truns = 900", "\tlast exit code = 1",
        "\tendpoints = {", "\t\t\"com.acme.loom.warp", "\t}", lines, "}",
    ].joined(separator: "\n")

    let detail = detail(from: .output(output)).value

    #expect(detail?.state == "running")
    #expect(detail?.runs == runs)
    #expect(detail?.lastExit == exit)
}

@Test(
    arguments: [
        ("0", 0), ("1000000000", 1_000_000_000), ("-1", nil), ("1000000001", nil),
        ("-9223372036854775808", nil), ("9223372036854775807", nil),
    ] as [(String, Int?)])
func aCountOfRunsThatCannotBeSoIsNone(written: String, runs: Int?) {
    let output = "gui/501/com.acme.loom = {\n\tstate = running\n\truns = \(written)\n}\n"

    let detail = detail(from: .output(output)).value

    #expect(detail?.state == "running")
    #expect(detail?.runs == runs)
}
