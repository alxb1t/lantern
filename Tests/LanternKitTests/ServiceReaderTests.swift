import LanternKit
import LanternPretend
import Testing

/// The services of a user's domain that holds these jobs.
private func services(from jobs: [[String: any Sendable]]) -> [Service]? {
    JobServiceReader(domain: .user(501), source: PretendJobs([.user(501): jobs])).read().value
}

@Test func aJobIsAService() {
    let services = services(from: [
        [
            "Label": "com.acme.loom", "PID": 412, "LastExitStatus": 0,
            "Program": "/opt/acme/bin/loom", "ProgramArguments": ["loom", "--warp", "a b"],
            "OnDemand": false,
        ]
    ])

    #expect(
        services == [
            Service(
                label: "com.acme.loom", domain: .user(501), processID: 412, lastExit: .code(0),
                program: "/opt/acme/bin/loom", arguments: ["loom", "--warp", "a b"],
                startsOnDemand: false)
        ])
}

@Test func whatAJobDoesNotSayIsLeftOpen() {
    #expect(
        services(from: [["Label": "com.acme.spindle"]]) == [
            Service(
                label: "com.acme.spindle", domain: .user(501), processID: nil, lastExit: .never,
                program: nil, arguments: [], startsOnDemand: nil)
        ])
}

@Test(arguments: [
    (0, LastExit.code(0)),
    (256, .code(1)),
    (19_968, .code(78)),
    (9, .signal(9)),
    (-9, .signal(9)),
    // The bit above the signal says that a core was written.
    (139, .signal(11)),
])
func theWaitStatusOfAJobSaysHowItsLastRunEnded(status: Int, exit: LastExit) {
    let job: [String: any Sendable] = ["Label": "com.acme.loom", "LastExitStatus": status]

    #expect(services(from: [job])?.first?.lastExit == exit)
}

@Test func withoutAProgramItIsTheFirstArgument() {
    let job: [String: any Sendable] = [
        "Label": "com.acme.loom", "ProgramArguments": ["/opt/acme/bin/loom", "--warp"],
    ]

    #expect(services(from: [job])?.first?.program == "/opt/acme/bin/loom")
}

@Test func aRunningAppIsNoService() {
    let services = services(from: [
        ["Label": "application.com.acme.LoomStudio.1152921500311879701", "PID": 412],
        ["Label": "com.acme.application.loom"],
        ["PID": 9],
    ])

    #expect(services?.map(\.label) == ["com.acme.application.loom"])
}

@Test func aServiceThatNeedsNoSessionIsOfTheUsersBackground() {
    let services = services(from: [
        ["Label": "com.acme.loom", "LimitLoadToSessionType": ["Aqua"]],
        ["Label": "com.acme.spindle", "LimitLoadToSessionType": ["Background"]],
    ])

    #expect(services?.map(\.domain) == [.user(501), .background(501)])
}

@Test func aServiceOfTheSystemIsOfTheSystemWhateverItsSession() {
    let jobs = PretendJobs([
        .system: [["Label": "com.acme.loomd", "LimitLoadToSessionType": ["Background"]]]
    ])

    let services = JobServiceReader(domain: .system, source: jobs).read().value

    #expect(services?.map(\.domain) == [.system])
}

@Test func eachDomainIsReadForItself() {
    let source = PretendJobs([.system: [["Label": "com.acme.loomd"]]])

    let system = JobServiceReader(domain: .system, source: source).read()
    let user = JobServiceReader(domain: .user(501), source: source).read()

    #expect(system.value?.map(\.domain) == [.system])
    #expect(user.value == nil)
    #expect(user.how == "SMCopyAllJobDictionaries")
}

@Test func aDomainWithoutAJobIsNoAnswer() {
    #expect(services(from: []) == nil)
}
