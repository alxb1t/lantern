import Foundation
import LanternKit
import LanternPretend
import Testing

/// The report on a pretend Mac, on which each reading takes 34 ms.
private func report(on mac: Mac) -> String {
    mac.report(folder: "/opt/acme/cloth", timedBy: PretendClock(step: .milliseconds(34)))
}

private func process(_ id: Int32, _ path: String, user: UInt32 = 501, cpu: Duration)
    -> RunningProcess
{
    RunningProcess(id: id, parent: 1, user: user, residentBytes: 0, cpuTime: cpu, path: path)
}

private func service(
    _ label: String, _ domain: ServiceDomain = .user(501), id: Int32? = nil,
    lastExit: LastExit = .code(0)
) -> Service {
    Service(
        label: label, domain: domain, processID: id, lastExit: lastExit, program: nil,
        arguments: [], startsOnDemand: nil)
}

/// The value of one line of the report, and the lines that belong to it.
private func value(_ name: String, on mac: Mac) throws -> (words: String, details: [String]) {
    let lines = report(on: mac).split(separator: "\n", omittingEmptySubsequences: false)
    let first = try #require(lines.lastIndex { $0.hasPrefix("\(name)  ") })
    let columns = lines[first].dropFirst(name.count).split(separator: "  ")
    let details = lines[(first + 1)...].prefix { $0.hasPrefix("   ") }
    return (
        try #require(columns.first).trimmingCharacters(in: .whitespaces),
        details.map { $0.trimmingCharacters(in: .whitespaces) }
    )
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
        ],
        disk: Disk(bytes: 494_400_000_000, freeBytes: 91_400_000_000),
        folderSizes: ["/opt/acme/cloth": FolderSize(bytes: 11_023_945_728, refused: 0)],
        power: Power(isOnMains: true, charge: 80),
        battery: Battery(cycles: 312, capacityPercent: 91, condition: "Good"),
        drive: Drive(
            selfTest: "Verified",
            log: DriveLog(
                criticalWarning: 0, percentageUsed: 4, bytesWritten: 12_345_600_000_000)),
        heat: .fair,
        temperatures: Temperatures(
            source: .controller,
            sensors: [
                Sensor(key: "Tp01", degrees: 41), Sensor(key: "Tp05", degrees: 47.52),
                Sensor(key: "Te04", degrees: 44), Sensor(key: "Tg0f", degrees: 60),
            ]),
        memory: Memory(
            bytes: 17_179_869_184, swapBytes: 8_589_934_592, swapUsedBytes: 7_301_444_403),
        pressure: .warning,
        crashes: Crashes(
            reports: [
                CrashReport(
                    process: "weaver", date: Date(timeIntervalSince1970: 1_798_288_200),
                    origin: .user)
            ], unreadable: []))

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

            Every service, those first that ended with an error or by a signal

            state             id  of      label
            running          412  user    com.acme.loom
            idle                  system  com.apple.shuttled

            What Lantern reads on this Mac

            load             4.30, 13.60 and 18.70 over 1, 5 and 15 minutes, on 10 cores                     pretended  34 ms
            processes        7, 3 of them of other users                                                     pretended  34 ms
                             the heaviest
                                2:03:04.05  Loom Studio
                                  16:40.25  spindled
                                  12:00.00  launchd
                                   1:02.50  weaver
                                   1:02.50  carder
                             the heaviest of root's
                                  16:40.25  spindled
            user services    1: 1 running, 0 idle, 0 ended with an error or by a signal                      pretended  34 ms
            system services  1: 0 running, 1 idle, 0 ended with an error or by a signal                      pretended  34 ms
            one service      com.acme.loom, runs: 1, none has ended                                          pretended  34 ms
                             state: running
                             program: /opt/acme/bin/loom
                             defined in: /Library/LaunchAgents/com.acme.loom.plist
            disk             494 GB, 91 GB free                                                              pretended  34 ms
            one folder       /opt/acme/cloth: 11.0 GB, 10765572 KB as du -sk counts                          pretended  34 ms
            power            on mains, the battery charged to 80%                                            pretended  34 ms
            battery          312 cycles, holds 91% of its design capacity, condition: Good                   pretended  34 ms
            SSD              self-test: Verified, wear: 4%, 12346 GB written                                 pretended  34 ms
            heat             thermal state fair                                                              pretended  34 ms
            degrees          hottest of the cores 47.5 °C                                                    pretended  34 ms
                             Te: 1 key, hottest 44.0 °C
                             Tg: 1 key, hottest 60.0 °C
                             Tp: 2 keys, hottest 47.5 °C
            memory           16 GB, 6.8 GB of 8 GB swap in use                                               pretended  34 ms
            pressure         warning                                                                         pretended  34 ms
            crashes          1 in 30 days, 0 of them the system's; the newest: weaver, 2026-12-26T12:30:00Z  pretended  34 ms
            """)
}

@Test func aValueTheMacDoesNotGiveIsNotAvailable() {
    let mac = Mac.pretend(
        load: nil, processes: nil, userServices: nil, systemServices: nil, serviceDetails: [:],
        disk: nil, folderSizes: [:], power: nil, battery: nil, drive: nil, heat: nil,
        temperatures: nil, memory: nil, pressure: nil, crashes: nil)

    #expect(
        report(on: mac) == """
            What Lantern reads on this Mac

            load             not available  pretended              34 ms
            processes        not available  pretended              34 ms
            user services    not available  pretended              34 ms
            system services  not available  pretended              34 ms
            one service      not available  no service to ask for  34 ms
            disk             not available  pretended              34 ms
            one folder       not available  pretended              34 ms
                             /opt/acme/cloth
            power            not available  pretended              34 ms
            battery          not available  pretended              34 ms
            SSD              not available  pretended              34 ms
            heat             not available  pretended              34 ms
            degrees          not available  pretended              34 ms
            memory           not available  pretended              34 ms
            pressure         not available  pretended              34 ms
            crashes          not available  pretended              34 ms
            """)
}

@Test func aReadingOfNoTimeSaysSo() {
    let report = Mac.pretend().report(
        folder: "/opt/acme/cloth", timedBy: PretendClock(step: .microseconds(300)))

    #expect(report.contains("pretended  under 1 ms"))
}

@Test func aServiceIsShownRunningIdleOrAsItEnded() {
    let mac = Mac.pretend(
        userServices: [
            service("com.acme.loom", id: 412, lastExit: .code(1)),
            service("com.acme.carder", lastExit: .code(0)),
            service("com.acme.spindle", lastExit: .code(78)),
            service("com.acme.weaver", lastExit: .never),
        ],
        systemServices: [
            service("com.acme.carderd", .system, lastExit: .signal(11)),
            // macOS ends an idle service so: no failure.
            service("com.acme.loomd", .system, lastExit: .signal(9)),
            service("com.acme.bobbind", .system, lastExit: .code(1)),
        ])

    #expect(
        report(on: mac).contains(
            """
            state             id  of      label
            exit code 1           system  com.acme.bobbind
            exit code 78          user    com.acme.spindle
            signal 11             system  com.acme.carderd
            running          412  user    com.acme.loom
            idle                  user    com.acme.carder
            idle                  system  com.acme.loomd
            idle                  user    com.acme.weaver

            """))
}

@Test func theServicesOfADomainAreCountedByWhatTheyDo() throws {
    let mac = Mac.pretend(
        userServices: [
            service("com.acme.loom", id: 412), service("com.acme.weaver", id: 413),
            service("com.acme.carder", lastExit: .signal(9)),
            service("com.acme.spindle", lastExit: .code(78)),
        ],
        systemServices: nil)

    #expect(
        try value("user services", on: mac).words
            == "4: 2 running, 1 idle, 1 ended with an error or by a signal")
    #expect(try value("system services", on: mac).words == "not available")
}

@Test(arguments: [
    // One that is not Apple's.
    (["com.apple.a", "com.acme.c"], ["com.acme.b"], "com.acme.b"),
    (["com.apple.a"], ["com.apple.b", "com.acme.c"], "com.acme.c"),
    // One that has run before one that may not have.
    (["com.acme.b"], ["com.acme.a", "com.acme.running"], "com.acme.running"),
    (["com.acme.failed"], ["com.acme.a", "com.acme.running"], "com.acme.failed"),
    // A Mac with Apple's alone, and one that has no session of a user.
    (["com.apple.b"], ["com.apple.a"], "com.apple.a"),
    (nil, ["com.apple.b", "com.apple.a"], "com.apple.a"),
])
func oneServiceIsShownInDetail(user: [String]?, system: [String], shown: String) throws {
    func made(_ label: String, _ domain: ServiceDomain) -> Service {
        service(
            label, domain, id: label.hasSuffix("running") ? 412 : nil,
            lastExit: .code(label.hasSuffix("failed") ? 1 : 0))
    }
    let detail = ServiceDetail(
        definition: nil, state: "not running", program: "/opt/acme/bin/loom", runs: 5,
        lastExit: .code(1))
    let mac = Mac.pretend(
        userServices: user?.map { made($0, .user(501)) },
        systemServices: system.map { made($0, .system) }, serviceDetails: [shown: detail])

    let line = try value("one service", on: mac)

    #expect(line.words == "\(shown), runs: 5, the last ended with exit code 1")
    #expect(
        line.details == [
            "state: not running", "program: /opt/acme/bin/loom", "defined in: not available",
        ])
}

@Test func whatIsRefusedInAFolderIsShown() throws {
    let sizes = ["/opt/acme/cloth": FolderSize(bytes: 512, refused: 2)]

    let line = try value("one folder", on: .pretend(folderSizes: sizes))

    // `du` counts the kilobytes that are begun.
    #expect(line.words == "/opt/acme/cloth: 1 KB, 1 KB as du -sk counts")
    #expect(line.details == ["refused, and not in the size: 2"])
}

@Test(arguments: [
    (Power(isOnMains: true, charge: 80), "on mains, the battery charged to 80%"),
    (Power(isOnMains: false, charge: 57), "on battery, charged to 57%"),
    (Power(isOnMains: false, charge: nil), "on battery"),
    (Power(isOnMains: true, charge: nil), "on mains"),
])
func whatTheMacRunsOnIsShown(power: Power, words: String) throws {
    #expect(try value("power", on: .pretend(power: power)).words == words)
}

@Test func theSelfTestAndTheWearOfTheDriveAreShownEachForItself() throws {
    func line(_ selfTest: String?, _ log: DriveLog?) throws -> (words: String, details: [String]) {
        try value("SSD", on: .pretend(drive: Drive(selfTest: selfTest, log: log)))
    }
    let log = DriveLog(criticalWarning: 0b101, percentageUsed: 130, bytesWritten: 0)

    #expect(try line("Verified", nil).words == "self-test: Verified, wear: not available")
    #expect(try line("Verified", nil).details == [])
    #expect(try line(nil, log).words == "self-test: not available, wear: 130%, 0 GB written")
    #expect(try line(nil, log).details == ["the drive warns, by the bits 101"])
}

@Test func degreesThatAreOfNoCoreSaySo() throws {
    let powerUnit = Temperatures(
        source: .powerUnit,
        sensors: [Sensor(key: "PMU tdie1", degrees: 38), Sensor(key: "PMU tdie2", degrees: 39.5)])
    let controller = Temperatures(
        source: .controller, sensors: [Sensor(key: "Tg0f", degrees: 60)])

    let onPowerUnit = try value("degrees", on: .pretend(temperatures: powerUnit))
    #expect(onPowerUnit.words == "hottest on the power unit 39.5 °C, no core among them")
    #expect(onPowerUnit.details == ["PMU tdie: 2 keys, hottest 39.5 °C"])
    #expect(
        try value("degrees", on: .pretend(temperatures: controller)).words
            == "hottest 60.0 °C, no core among them")
}

@Test func theCrashesAreCountedAndTheNewestIsNamed() throws {
    let crashes = Crashes(
        reports: [
            CrashReport(
                process: "shuttled", date: Date(timeIntervalSince1970: 1_798_351_200),
                origin: .system),
            CrashReport(
                process: "weaver", date: Date(timeIntervalSince1970: 1_798_288_200), origin: .user),
        ], unreadable: ["/Library/Logs/DiagnosticReports/Retired"])

    let line = try value("crashes", on: .pretend(crashes: crashes))

    #expect(
        line.words
            == "2 in 30 days, 1 of them the system's; the newest: shuttled, 2026-12-27T06:00:00Z")
    #expect(line.details == ["not readable: /Library/Logs/DiagnosticReports/Retired"])
}

@Test func aMacWithoutACrashSaysSo() throws {
    #expect(
        try value("crashes", on: .pretend()).words == "0 in 30 days, 0 of them the system's")
}
