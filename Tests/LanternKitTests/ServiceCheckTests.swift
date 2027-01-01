import LanternPretend
import Synchronization
import Testing

@testable import LanternKit

// A service is Apple's by the file that defines it, never by its label (plan 11, D3 and D4). One with a label of
// Apple's is expected to be Apple's, and is printed once to see whether it is, a few at each reading.

private let home = Mac.pretendHome
private let agents = "\(home)/Library/LaunchAgents"
private let system = "/System/Library/LaunchAgents"

/// The prints that were asked for, each with the minute of the pretend time.
private final class Prints: Sendable {
    private let asked = Mutex<[(minute: Int, label: String)]>([])
    var all: [(minute: Int, label: String)] { asked.withLock(\.self) }
    var labels: [String] { all.map(\.label) }
    func add(_ label: String, at time: Duration = .zero) {
        asked.withLock { $0.append((Int(time / .seconds(60)), label)) }
    }
}

private func services(
    _ labels: [String], in domain: ServiceDomain = .user(Mac.pretendUser)
) -> [Service] {
    labels.map {
        Service(
            label: $0, domain: domain, processID: nil, lastExit: .code(0),
            program: "\(home)/bin/loom", arguments: ["loom"], startsOnDemand: true)
    }
}

private func printed(definedIn folder: String, _ label: String) -> ServiceDetail {
    ServiceDetail(
        definition: "\(folder)/\(label).plist", state: "not running", program: nil, runs: 2,
        lastExit: .code(0))
}

/// An engine that has read its services so many times, one a minute, with these services of the user's. `folder` says
/// where each is defined, and nothing for a print that fails.
private func trial(
    _ labels: [String], readings: Int = 3, prints: Prints,
    folder: @escaping @Sendable (String) -> String?
) async throws -> EngineTrial {
    let time = PretendTime()
    let trial = try await EngineTrial(
        time: time,
        changing: { mac in
            mac.userServices = PretendReader(services(labels))
            mac.systemServices = PretendReader([])
            mac.serviceDetail = PretendServiceDetailReader { label, _ in
                prints.add(label, at: time.now.elapsed)
                return folder(label).map { printed(definedIn: $0, label) }
            }
        })
    await trial.run(for: .seconds(Double(readings * 60 - 30)))
    return trial
}

@Test func aLabelOfApplesDoesNotMakeAServiceApples() async throws {
    let prints = Prints()

    let trial = try await trial(["com.apple.shuttled"], prints: prints) { _ in agents }

    let service = try #require(await trial.engine.services?.first)
    #expect(service.owner == .mine)
    #expect(service.runs == 2)
    #expect(service.counts?.runs == 2)
    #expect(service.definition == "\(agents)/com.apple.shuttled.plist")
    // As any other service, it is printed at each reading.
    #expect(prints.all.map(\.minute) == [0, 1, 2])
}

@Test func aServiceWithSuchALabelThatTheSystemDefinesIsPrintedOnce() async throws {
    let prints = Prints()

    let trial = try await trial(["com.apple.shuttled"], prints: prints) { _ in system }

    let service = try #require(await trial.engine.services?.first)
    #expect(service.owner == .apple)
    #expect(service.runs == nil)
    #expect(service.definition == "\(system)/com.apple.shuttled.plist")
    #expect(prints.labels == ["com.apple.shuttled"])
}

/// A print that fails is no check: until there is one the service stands with Apple's, and it is asked again.
@Test func aCheckThatFailsIsAskedAgain() async throws {
    let prints = Prints()

    let trial = try await trial(["com.apple.shuttled"], prints: prints) { label in
        prints.all.count < 3 ? nil : agents
    }

    #expect(try #require(await trial.engine.services?.first).owner == .mine)
    #expect(prints.all.map(\.minute) == [0, 1, 2])
}

@Test func theChecksAreSpreadOverTheReadingsOfAnHourTheUsersFirst() async throws {
    let prints = Prints()
    let ofTheUser = (100..<300).map { "com.apple.user.\($0)" }
    let ofTheSystem = (100..<300).map { "com.apple.system.\($0)" }
    let time = PretendTime()
    let trial = try await EngineTrial(
        time: time,
        changing: { mac in
            mac.userServices = PretendReader(services(ofTheUser))
            mac.systemServices = PretendReader(services(ofTheSystem, in: .system))
            mac.serviceDetail = PretendServiceDetailReader { label, _ in
                prints.add(label, at: time.now.elapsed)
                return printed(definedIn: system, label)
            }
        })

    await trial.run(for: .seconds(3_570))

    let readings = Dictionary(grouping: prints.all, by: \.minute)
    #expect(readings.values.allSatisfy { $0.count <= Limits.checksAtAReading })
    #expect(prints.labels == ofTheUser + ofTheSystem)
    #expect(await trial.engine.services?.allSatisfy(\.isApples) == true)
}

/// A real Mac has about 540 of them in the user's domains and 420 in the system's. All are checked well within the 60
/// readings of an hour on mains: there is room for a missed reading, a failed print and some hundred services more.
@Test func theLimitChecksThoseOfARealMacInAnHourWithRoomToSpare() {
    let ofTheUser = (0..<540).map { "com.apple.user.\($0)" }
    let ofTheSystem = (0..<420).map { "com.apple.system.\($0)" }
    var mac = Mac.pretend()
    mac.userServices = PretendReader(services(ofTheUser))
    mac.systemServices = PretendReader(services(ofTheSystem, in: .system))
    let prints = Prints()
    mac.serviceDetail = PretendServiceDetailReader { label, _ in
        prints.add(label)
        return printed(definedIn: system, label)
    }
    let reader = ServiceListReader(mac)

    for _ in 0..<50 { _ = reader.read() }
    #expect(prints.all.count == 960)
    #expect(Limits.servicesOnMains * 60 == .seconds(3_600))
}

/// Those whose print fails do not keep the others waiting: each of the others is asked before one is asked again.
@Test func aPrintThatAlwaysFailsKeepsNoOtherWaiting() {
    let labels = (100..<140).map { "com.apple.\($0)" }
    let failing = Set(labels.prefix(Limits.checksAtAReading + 4))
    var mac = Mac.pretend()
    mac.userServices = PretendReader(services(labels))
    mac.systemServices = PretendReader([])
    let prints = Prints()
    mac.serviceDetail = PretendServiceDetailReader { label, _ in
        prints.add(label)
        return failing.contains(label) ? nil : printed(definedIn: system, label)
    }
    let reader = ServiceListReader(mac)

    for _ in 0..<3 { _ = reader.read() }

    #expect(Set(prints.labels) == Set(labels))
    // And those that failed are asked again.
    for _ in 0..<2 { _ = reader.read() }
    #expect(failing.allSatisfy { label in prints.labels.count { $0 == label } >= 2 })
}

/// A print that never succeeds would leave a label of Apple's as the proof again: a service can make its own print
/// longer than a tool may write. After a few failed prints it is a service as any other.
@Test func aCheckThatAlwaysFailsEndsAndTheServiceIsNotApples() async throws {
    let prints = Prints()

    let trial = try await trial(["com.apple.shuttled"], readings: 2, prints: prints) { _ in nil }

    #expect(try #require(await trial.engine.services?.first).owner == .apple)
    await trial.run(for: .seconds(240))

    #expect(try #require(await trial.engine.services?.first).owner == .otherSoftware)
    // From then on it is printed at each reading.
    #expect(prints.all.map(\.minute) == [0, 1, 2, 3, 4, 5])
}

/// Also one of Apple's whose prints failed: it is printed on, and the first print that succeeds tells.
@Test func oneWhosePrintsFailedForAWhileIsApplesAfterAll() async throws {
    let prints = Prints()

    let trial = try await trial(["com.apple.shuttled"], readings: 8, prints: prints) { _ in
        prints.all.count < 6 ? nil : system
    }

    #expect(try #require(await trial.engine.services?.first).owner == .apple)
    #expect(prints.all.map(\.minute) == [0, 1, 2, 3, 4, 5])
}
