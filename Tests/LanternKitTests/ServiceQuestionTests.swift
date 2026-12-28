import Foundation
import LanternPretend
import Testing

@testable import LanternKit

private let home = Mac.pretendHome
private let loomFile = "\(home)/Library/LaunchAgents/com.acme.loom.plist"
private let shuttleFile = "/System/Library/LaunchDaemons/com.apple.shuttled.plist"
private let loom = ServiceID(label: "com.acme.loom", domain: .user(Mac.pretendUser))
private let shuttle = ServiceID(label: "com.apple.shuttled", domain: .system)

/// An engine that has read its services once: one of the user's, and one of Apple's.
private func trial(
    loomFile file: String = loomFile, asked: Counter = Counter()
) async throws -> EngineTrial {
    let trial = try await EngineTrial(changing: { mac in
        mac.serviceDetail = PretendServiceDetailReader { label, _ in
            asked.add()
            return ServiceDetail(
                definition: label == "com.acme.loom" ? file : shuttleFile,
                state: "not running", program: nil, runs: 3, lastExit: .code(0))
        }
        mac.definitions = PretendDefinitionReader([
            file: ServiceDefinition(runsAtLoad: true),
            shuttleFile: ServiceDefinition(isKeptRunning: true),
        ])
    })
    await trial.run(for: .seconds(1))
    return trial
}

extension EngineTrial {
    fileprivate func file(of id: ServiceID) async -> String? {
        await engine.services?.first { $0.id == id }?.definition
    }
}

@Test func theDefinitionOfAServiceIsReadFromItsFile() async throws {
    let trial = try await trial()

    #expect(await trial.engine.definition(of: loom) == ServiceDefinition(runsAtLoad: true))
}

/// Of Apple's, no print was asked for: it is now, and the service's file is known from then on.
@Test func theDefinitionOfOneOfApplesIsAskedFor() async throws {
    let asked = Counter()
    let trial = try await trial(asked: asked)
    #expect(await trial.file(of: shuttle) == nil)
    let before = asked.value

    #expect(await trial.engine.definition(of: shuttle) == ServiceDefinition(isKeptRunning: true))

    #expect(await trial.file(of: shuttle) == shuttleFile)
    #expect(asked.value == before + 1)
    await trial.run(for: .seconds(300))
    #expect(await trial.file(of: shuttle) == shuttleFile)
}

@Test func theRunsOfOneOfApplesAreAskedForOneAtATime() async throws {
    let asked = Counter()
    let trial = try await trial(asked: asked)
    let before = asked.value

    #expect(await trial.engine.runs(of: shuttle)?.runs == 3)

    #expect(asked.value == before + 1)
    #expect(await trial.file(of: shuttle) == shuttleFile)
}

@Test func ofAServiceThatIsNotThereNothingIsAsked() async throws {
    let asked = Counter()
    let trial = try await trial(asked: asked)
    let gone = ServiceID(label: "com.acme.gone", domain: .system)
    let before = asked.value

    #expect(await trial.engine.definition(of: gone) == nil)
    #expect(await trial.engine.runs(of: gone) == nil)
    #expect(asked.value == before)
}

@Test func aDefinitionInAGuardedFolderIsNotOpened() async throws {
    let trial = try await trial(loomFile: "\(home)/Documents/com.acme.loom.plist")

    #expect(await trial.engine.definition(of: loom) == nil)
}
