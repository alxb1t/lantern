import Foundation
import LanternPretend
import Testing

@testable import LanternKit

// Nothing that a service can write ends the app, and one whose own words hold a line break is not printed at all
// (plan 11, D5).

private let loom = ServiceID(label: "com.acme.loom", domain: .user(Mac.pretendUser))

private func service(
    _ label: String = loom.label, program: String? = "/opt/acme/bin/loom",
    arguments: [String] = ["loom"]
) -> Service {
    Service(
        label: label, domain: loom.domain, processID: nil, lastExit: .code(1), program: program,
        arguments: arguments, startsOnDemand: nil)
}

private func printed(runs: Int?, state: String = "running") -> ServiceDetail {
    ServiceDetail(
        definition: "/Library/LaunchAgents/com.acme.loom.plist", state: state, program: nil,
        runs: runs, lastExit: .code(1))
}

private func trial(
    _ service: Service, detail: @escaping @Sendable (Duration) -> ServiceDetail
) async throws -> EngineTrial {
    let time = PretendTime()
    return try await EngineTrial(
        time: time,
        changing: { mac in
            mac.userServices = PretendReader([service])
            mac.systemServices = PretendReader([])
            mac.serviceDetail = PretendServiceDetailReader { _, _ in detail(time.now.elapsed) }
        })
}

@Test(arguments: [
    service("com.acme.loom\ncom.acme.warp"), service(program: "/opt/acme/loom\r\nwarp"),
    service(arguments: ["loom", "set -e\nrun"]), service(arguments: ["loom", "a\u{2028}b"]),
    service("com.apple.shuttled", arguments: ["a\rb"]),
])
func aServiceWithALineBreakInItsOwnWordsIsNotPrinted(service: Service) async throws {
    let asked = Counter()
    let trial = try await trial(service) { _ in
        asked.add()
        return printed(runs: 3)
    }
    await trial.run(for: .seconds(90))
    let id = ServiceID(label: service.label, domain: service.domain)

    #expect(await trial.engine.definition(of: id) == nil)
    #expect(await trial.engine.runs(of: id) == nil)

    #expect(asked.value == 0)
    // Without a print nothing tells that it is Apple's, whatever its label.
    let known = try #require(await trial.engine.services?.first)
    #expect(known.owner == .otherSoftware)
    #expect(known.runs == nil)
    #expect(known.definition == nil)
}

/// A count that a reader other than `launchctl` could give: the largest and the smallest whole number, one after the
/// other.
@Test(arguments: [[Int.min, Int.max, Int.min], [Int.max, Int.min, Int.max], [0, Int.max, 1]])
func noSumOfRunsTraps(counts: [Int]) async throws {
    let trial = try await trial(service()) { time in
        let reading = min(Int(time / .seconds(60)), counts.count - 1)
        return printed(runs: counts[reading], state: reading == 1 ? "not running" : "running")
    }

    await trial.run(for: .seconds(Double(counts.count * 60)))

    #expect(await trial.engine.services?.count == 1)
}

/// Counts that a damaged record can hold. A sum that cannot be made changes nothing, and says so.
@Test(arguments: [
    (Int.max, 0, 0, 0, 0), (0, Int.max, 0, 0, 0), (0, 0, Int.max, 0, 0),
    (0, 0, 0, Int.min, 0), (0, 0, 0, 0, Int.min),
])
func aTallyWithNumbersThatCannotBeSummedIsLeftAsItWas(
    runs: Int, seen: Int, failed: Int, reported: Int, ended: Int
) {
    var tally = ServiceTally(
        counts: ServiceCounts(
            runs: runs, seenRuns: seen, failedRuns: failed, firstSeen: noticeMorning(),
            lastRun: nil), reported: reported, reportedEnded: ended)
    let before = tally

    let isTaken = tally.take(
        runs: 1_000_000_000, isRunning: false, lastExit: .code(1), at: noticeMorning(60),
        isSeen: true)

    #expect(!isTaken)
    #expect(tally == before)
}

@Test(arguments: [Int.max, Int.min])
func aTallyBeginsWithAnyCount(runs: Int) {
    var tally = ServiceTally(runs: runs, isRunning: true, at: noticeMorning())

    tally.take(
        runs: runs == .max ? .min : .max, isRunning: true, lastExit: .code(1),
        at: noticeMorning(60),
        isSeen: true)

    #expect(tally.counts.seenRuns >= 0)
}

/// A record with such counts: the service is counted anew from its next print.
@Test func countsThatCannotBeSummedBeginAnew() async throws {
    let folder = try TemporaryFolder()
    do {
        let database = try Record(folder: folder.url).database
        try database.run("INSERT INTO service VALUES (1, 'gui/501', 'com.acme.loom')")
        try database.run(
            "INSERT INTO service_state VALUES (1, ?, 0)", .int(noticeMorning().second - 60))
        try database.run(
            "INSERT INTO service_count VALUES (1, ?, 0, 0, ?, 1, 1, NULL, NULL, NULL)",
            .int(Int.max), .int(noticeMorning().second - 60))
    }
    let trial = try await EngineTrial(
        in: folder,
        changing: { mac in
            mac.userServices = PretendReader([service()])
            mac.systemServices = PretendReader([])
            mac.serviceDetail = PretendServiceDetailReader { _, _ in printed(runs: 7) }
        })

    await trial.run(for: .seconds(1))

    #expect(await trial.engine.services?.first?.counts?.runs == 7)
}
