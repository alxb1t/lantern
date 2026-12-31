import Foundation
import LanternPretend
import Testing

@testable import LanternKit

private let home = Mac.pretendHome
private let clock = ClockStyle(has24Hours: true, timeZone: .gmt)

private func service(
    _ label: String, _ domain: ServiceDomain = .user(Mac.pretendUser),
    lastExit: LastExit = .code(0),
    program: String = "/opt/acme/bin/loom"
) -> Service {
    Service(
        label: label, domain: domain, processID: nil, lastExit: lastExit, program: program,
        arguments: [program], startsOnDemand: nil)
}

private func file(of label: String) -> String {
    if label.hasPrefix("com.apple.") { return "/System/Library/LaunchDaemons/\(label).plist" }
    let folder = label == "com.acme.commit" ? home + "/Library" : "/Library"
    return "\(folder)/LaunchAgents/\(label).plist"
}

/// One of one's own that fails, one of other software that fails too, one that is well, and two of Apple's.
private func mac(failing: Bool = true, asked: Counter = Counter()) -> Mac {
    var mac = Mac.pretend(
        userServices: [
            service(
                "com.acme.commit", lastExit: .code(failing ? 1 : 0),
                program: "\(home)/bin/commit"),
            service("com.acme.loom"),
        ],
        systemServices: [
            service("com.acme.spindle", .system, lastExit: .signal(failing ? 6 : 9)),
            service("com.apple.shuttled", .system, lastExit: .signal(9)),
            service("com.apple.spindled", .system),
        ],
        definitions: [
            file(of: "com.acme.commit"): ServiceDefinition(times: [.init(minute: 0, hour: 2)])
        ])
    mac.serviceDetail = PretendServiceDetailReader { label, _ in
        asked.add()
        return ServiceDetail(
            definition: file(of: label), state: "not running", program: nil, runs: 1, lastExit: nil)
    }
    return mac
}

@Test func theListHasTheCountTheGroupsAndEachServiceThatFails() {
    #expect(
        mac().servicesReport(clock: clock) == """
            5 services, 2 failing

            Mine            1
            Other software  2
            Apple           2

            com.acme.commit   failing  Mine            last exit 1         every night at 02:00
            com.acme.spindle  failing  Other software  last exit signal 6  not available
            """)
}

@Test func withNoneFailingTheCountsStandAlone() {
    #expect(
        mac(failing: false).servicesReport(clock: clock) == """
            5 services, none failing

            Mine            1
            Other software  2
            Apple           2
            """)
}

/// The list is read once, and it then checks every label of Apple's: its groups count no service as Apple's for
/// its label alone.
@Test func theGroupsOfOneReadingGoByTheFilesOfAll() {
    var mac = Mac.pretend(
        userServices: (100..<150).map { service("com.apple.shuttled\($0)") }, systemServices: [])
    mac.serviceDetail = PretendServiceDetailReader { label, _ in
        let folder = label == "com.apple.shuttled149" ? "\(home)/Library" : "/System/Library"
        return ServiceDetail(
            definition: "\(folder)/LaunchAgents/\(label).plist", state: "not running",
            program: nil, runs: 1, lastExit: nil)
    }

    #expect(
        mac.servicesReport(clock: clock) == """
            50 services, none failing

            Mine            0
            Other software  1
            Apple           49
            """)
}

@Test func withoutServicesTheListSaysSo() {
    let mac = Mac.pretend(userServices: nil, systemServices: nil)

    #expect(mac.servicesReport(clock: clock) == "The services are not available")
}

/// Asked for, the run counts of Apple's are read one after the other, and the time is named.
@Test func theRunCountsOfApplesAreTimedWhenAskedFor() {
    let asked = Counter()
    let list = mac(failing: false, asked: asked)
    #expect(!list.servicesReport(clock: clock).contains("run counts"))
    let usual = asked.value

    let report = list.servicesReport(clock: clock, withRunsOfApples: true, timedBy: StillClock())

    #expect(report.hasSuffix("\n\nApple's run counts: 2 of 2 read in 0.0 s"))
    #expect(asked.value == 2 * usual + 2)
}

/// A clock that stands still.
private struct StillClock: Clock {
    typealias Instant = ContinuousClock.Instant
    let now = ContinuousClock.now
    let minimumResolution = Duration.zero
    func sleep(until deadline: Instant, tolerance: Duration?) async throws {}
}

@Test(arguments: [
    (LastExit.never, "none"), (.code(0), "0"), (.code(78), "78"), (.signal(6), "signal 6"),
])
func theLastExitHasShortWords(lastExit: LastExit, words: String) {
    #expect(lastExit.inColumn == words)
}

@Test(arguments: [
    ([ServiceState.idle, .running], "2 services, none failing"),
    ([.failing], "1 service, 1 failing"),
    ([.crashLooping, .failing, .failing, .idle], "4 services, 1 crash-looping, 2 failing"),
    ([.crashLooping], "1 service, 1 crash-looping"),
])
func theHeaderCountsTheServicesAndThoseThatFail(states: [ServiceState], words: String) {
    let services = states.enumerated().map { number, state in
        KnownService(
            id: ServiceID(label: "com.acme.loom-\(number)", domain: .system), state: state,
            since: .distantPast, lastExit: .code(0), owner: .otherSoftware)
    }

    #expect(services.headline == words)
}
