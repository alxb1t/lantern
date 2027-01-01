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
    // From then on it is asked again in its turn, and one alone has one at each reading.
    #expect(prints.all.map(\.minute) == [0, 1, 2, 3, 4, 5])
}

/// What the services of `Readings` are, and where each is defined: a test changes both as it goes.
private final class PretendChecks: Sendable {
    let labels: Mutex<[String]>
    let folders: Mutex<[String: String]>
    init(_ labels: [String], _ folders: [String: String]) {
        self.labels = Mutex(labels)
        self.folders = Mutex(folders)
    }
}

/// A reader of services of the user's with a label of Apple's, of which those in `folders` are defined there and the
/// print of all others fails. `read` gives the labels that one reading printed.
private final class Readings {
    private let reader: ServiceListReader
    private let prints: Prints
    private let mac: PretendChecks
    private(set) var list: [ServiceList.Entry] = []

    init(_ labels: [String], folders: [String: String] = [:]) {
        let there = PretendChecks(labels, folders)
        let prints = Prints()
        var mac = Mac.pretend()
        mac.userServices = PretendReader { services(there.labels.withLock(\.self)) }
        mac.systemServices = PretendReader([])
        mac.serviceDetail = PretendServiceDetailReader { label, _ in
            prints.add(label)
            return there.folders.withLock { $0[label] }.map { printed(definedIn: $0, label) }
        }
        reader = ServiceListReader(mac)
        self.mac = there
        self.prints = prints
    }

    func add(_ more: [String]) { mac.labels.withLock { $0 += more } }

    func define(_ label: String, in folder: String) {
        mac.folders.withLock { $0[label] = folder }
    }

    @discardableResult
    func read() -> [String] {
        let before = prints.all.count
        list = reader.read().value?.user ?? []
        return Array(prints.labels.dropFirst(before))
    }

    func owner(of label: String) -> ServiceOwner? {
        list.first { $0.service.label == label }?.owner
    }
}

private let failing = (100..<182).map { "com.apple.mute.\($0)" }
private let ofApples = (100..<300).map { "com.apple.shuttle.\($0)" }
private let allOfThemApples = Dictionary(uniqueKeysWithValues: ofApples.map { ($0, system) })

/// On a real Mac some tens may have no print. Those whose checks have failed too often are asked again a few at a
/// reading, by turns: over hours no reading grows dearer than one of the checks.
@Test func thoseWhosePrintAlwaysFailsAreAskedAFewAtAReading() {
    let readings = Readings(failing + ofApples, folders: allOfThemApples)

    // All are checked within half an hour.
    let first = (0..<30).map { _ in readings.read() }
    #expect(first.allSatisfy { $0.count <= Limits.checksAtAReading })

    let later = (0..<270).map { _ in readings.read() }
    #expect(later.allSatisfy { $0.count == Limits.failedPrintsAtAReading })
    // None waits for ever: each has its turn once the others have had theirs.
    let turns = (failing.count + Limits.failedPrintsAtAReading - 1) / Limits.failedPrintsAtAReading
    for start in 0...(later.count - turns) {
        #expect(Set(later[start..<start + turns].joined()) == Set(failing))
    }
    #expect(failing.allSatisfy { readings.owner(of: $0) == .otherSoftware })
    #expect(ofApples.allSatisfy { readings.owner(of: $0) == .apple })
}

@Test func thoseNotCheckedYetComeBeforeThoseWhosePrintAlwaysFails() {
    let readings = Readings(failing)
    for _ in 0..<20 { readings.read() }
    let new = (100..<130).map { "com.apple.new.\($0)" }
    readings.add(new)

    #expect(readings.read() == Array(new.prefix(Limits.checksAtAReading)))
    // What the checks leave of a reading is for those that failed.
    let next = readings.read()
    #expect(next.count { new.contains($0) } <= Limits.checksAtAReading)
    #expect(next.count <= Limits.checksAtAReading)
}

/// The first print that succeeds tells, also of one whose checks had failed.
@Test func onePrintThatSucceedsAtLastSaysWhereTheServiceGoes() {
    let readings = Readings(failing)
    for _ in 0..<20 { readings.read() }
    let (apples, mine) = (failing[40], failing[41])
    readings.define(apples, in: system)
    readings.define(mine, in: agents)

    let turn = (0..<failing.count).flatMap { _ in readings.read() }

    // Apple's is printed no more, and the other at each reading as any service.
    #expect(turn.count { $0 == apples } == 1)
    #expect(readings.owner(of: apples) == .apple)
    #expect(readings.owner(of: mine) == .mine)
    let next = readings.read()
    #expect(next.contains(mine) && next.count == Limits.failedPrintsAtAReading + 1)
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
