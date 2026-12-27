import LanternKit
import LanternPretend
import Testing

/// The report on a pretend Mac, on which each reading takes 34 ms.
private func report(on mac: Mac) -> String {
    mac.report(timedBy: PretendClock(step: .milliseconds(34)))
}

private func process(_ id: Int32, _ path: String, user: UInt32 = 501, cpu: Duration)
    -> RunningProcess
{
    RunningProcess(id: id, parent: 1, user: user, residentBytes: 0, cpuTime: cpu, path: path)
}

@Test func theReportShowsEachValueHowItWasReadAndHowLongThatTook() {
    let mac = Mac.pretend(
        load: Load(oneMinute: 4.3, fiveMinutes: 13.6, fifteenMinutes: 18.704, cores: 10),
        processes: [
            process(1, "/sbin/launchd", user: 0, cpu: .seconds(720)),
            process(77, "/usr/libexec/spindled", user: 0, cpu: .milliseconds(1_000_250)),
            process(88, "/usr/libexec/shuttled", user: 88, cpu: .milliseconds(40)),
            process(412, "/Applications/Loom Studio", cpu: .milliseconds(7_384_050)),
            process(413, "/opt/acme/bin/weaver", cpu: .milliseconds(62_500)),
            process(5_120, "/opt/acme/bin/carder", cpu: .milliseconds(62_500)),
            process(20_480, "-zsh", cpu: .zero),
        ])

    #expect(
        report(on: mac) == """
            Every process, by the CPU time it has used

                CPU time     id   user  program
              2:03:04.05    412    501  /Applications/Loom Studio
                16:40.25     77      0  /usr/libexec/spindled
                12:00.00      1      0  /sbin/launchd
                 1:02.50    413    501  /opt/acme/bin/weaver
                 1:02.50   5120    501  /opt/acme/bin/carder
                 0:00.04     88     88  /usr/libexec/shuttled
                 0:00.00  20480    501  -zsh

            What Lantern reads on this Mac

            load       4.30, 13.60 and 18.70 over 1, 5 and 15 minutes, on 10 cores  pretended  34 ms
            processes  7, 3 of them of other users                                  pretended  34 ms
                       the heaviest
                          2:03:04.05  Loom Studio
                            16:40.25  spindled
                            12:00.00  launchd
                             1:02.50  weaver
                             1:02.50  carder
                       the heaviest of root's
                            16:40.25  spindled
            """)
}

@Test func aValueTheMacDoesNotGiveIsNotAvailable() {
    #expect(
        report(on: .pretend(load: nil, processes: nil)) == """
            What Lantern reads on this Mac

            load       not available  pretended  34 ms
            processes  not available  pretended  34 ms
            """)
}

@Test func aReadingOfNoTimeSaysSo() {
    let report = Mac.pretend().report(timedBy: PretendClock(step: .microseconds(300)))

    #expect(report.contains("pretended  under 1 ms"))
}
