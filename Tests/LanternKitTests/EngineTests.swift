import Foundation
import LanternKit
import LanternPretend
import Testing

@Test func aMinuteGivesOneRowWithItsLoadAndItsProcesses() async throws {
    let programs = [
        PretendProgram(
            id: 20, path: "/opt/acme/bin/loom", cores: 0.5, residentBytes: 4_096,
            before: .seconds(900)),
        PretendProgram(
            id: 21, path: "/opt/acme/bin/weaver", cores: 1.5, residentBytes: 1_024),
        PretendProgram(id: 22, path: "/opt/acme/bin/loom", cores: 0.25, residentBytes: 2_048),
        PretendProgram(id: 23, path: "/opt/acme/bin/spindle", cores: 0),
    ]
    let trial = try await EngineTrial(
        load: { $0 / .seconds(20) }, processes: { programs.running(at: $0) })

    await trial.run(for: .seconds(60))

    let minutes = try await trial.minutes()
    #expect(minutes.map(trial.seconds) == [0...60])
    #expect(minutes.map(\.load) == [3])
    #expect(minutes.map(\.cores) == [10])
    // The two looms are one row, and what does nothing has none.
    #expect(
        try await trial.processes() == [
            ProcessUse(
                name: "weaver", app: nil, cpuTime: .seconds(90), over: .seconds(60),
                residentBytes: 1_024),
            ProcessUse(
                name: "loom", app: nil, cpuTime: .seconds(45), over: .seconds(60),
                residentBytes: 6_144),
        ])
}

@Test func theLoadOfARowIsTheHighestThatWasRead() async throws {
    let trial = try await EngineTrial(load: { $0 == .seconds(80) ? 190 : 70 })

    await trial.run(for: .seconds(180))

    #expect(try await trial.minutes().map(\.load) == [70, 190, 70])
}
