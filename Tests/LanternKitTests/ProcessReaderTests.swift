import LanternKit
import LanternPretend
import Testing

/// The processes that `ps` gives, when it writes this.
private func processes(from output: String) -> [RunningProcess]? {
    PsProcessReader(tools: PretendToolRunner([.ps: .output(output)])).read().value
}

@Test func aLineOfPsIsAProcess() {
    let processes = processes(from: "  412     1   501  20480   0:07.25 /opt/acme/bin/weaver\n")

    #expect(
        processes == [
            RunningProcess(
                id: 412, parent: 1, user: 501, residentBytes: 20_971_520,
                cpuTime: .milliseconds(7_250), path: "/opt/acme/bin/weaver")
        ])
}

@Test(arguments: [
    ("0:00.04", Duration.milliseconds(40)),
    ("1:02.50", .milliseconds(62_500)),
    // `ps` of macOS counts on in minutes; others go over to hours.
    ("754:03.10", .milliseconds(45_243_100)),
    ("12:34:03.10", .milliseconds(45_243_100)),
])
func theCPUTimeOfPsIsRead(written: String, time: Duration) {
    #expect(processes(from: "9 1 0 64 \(written) /sbin/loom")?.first?.cpuTime == time)
}

@Test func aPathKeepsItsSpaces() {
    let path = "/Applications/Loom Studio.app/Contents/MacOS/Loom  Studio"

    #expect(processes(from: "9 1 501 64 0:01.00 \(path)")?.first?.path == path)
}

@Test func aLineThatIsNoProcessIsLeftOut() {
    let output = """
          1     0     0  10240  12:00.00 /sbin/launchd
        ps: something it says
          7     1     0   1024   later /usr/libexec/spindled

          8     1    88   2048   0:03.00 /usr/libexec/shuttled
        """

    #expect(processes(from: output)?.map(\.id) == [1, 8])
}

/// Its memory, in bytes, is no number that there is (plan 11, R1-7).
@Test func aLineWhoseMemoryCannotBeTrueIsLeftOut() {
    let output = """
          1     0     0  10240  12:00.00 /sbin/launchd
          7     1     0  9223372036854775807   0:01.00 /usr/libexec/spindled
          8     1    88   2048   0:03.00 /usr/libexec/shuttled
        """

    #expect(processes(from: output)?.map(\.id) == [1, 8])
}

@Test(arguments: [ToolOutcome.late, .notStarted, .failed(1), .output("")])
func withoutAnAnswerOfPsThereAreNoProcesses(outcome: ToolOutcome) {
    let reading = PsProcessReader(tools: PretendToolRunner([.ps: outcome])).read()

    #expect(reading.value == nil)
    #expect(reading.how == "/bin/ps")
}
