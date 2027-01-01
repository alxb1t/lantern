import Foundation
import LanternPretend
import Synchronization
import Testing

@testable import LanternKit

/// The looks of the icon on a Mac of 10 cores: one after each of these readings of the load, and one when it is told
/// that there is no data. Nothing is a reading that was missed.
private func looks(after readings: [Double?]) async throws -> [IconLook] {
    let left = Mutex(readings[...])
    let trial = try await EngineTrial(load: { _ in left.withLock { $0.popFirst() ?? nil } })
    var rule = IconRule()
    var looks: [IconLook] = []
    while left.withLock({ !$0.isEmpty }) {
        // No two readings are in one second.
        for change in await trial.told(in: .seconds(1)) {
            await rule.follow(change, of: trial.engine)
            if change == .load || change == .noData { looks.append(rule.icon.look) }
        }
    }
    return looks
}

@Test func beforeAnyReadingTheIconHasNoData() {
    #expect(IconRule().icon == MenuBarIcon(look: .noData, isMarked: false))
}

@Test(.timeLimit(.minutes(2)), arguments: [(2.0, IconLook.calm), (70, .busy), (140, .overloaded)])
func theFirstReadingGivesTheLookAtOnce(load: Double, look: IconLook) async throws {
    #expect(try await looks(after: [load]) == [look])
}

@Test(.timeLimit(.minutes(2))) func aLoadThatJumpsForOneReadingDoesNotChangeTheLook() async throws {
    #expect(try await looks(after: [2, 140, 2, 140, 2]) == [.calm, .calm, .calm, .calm, .calm])
}

@Test(.timeLimit(.minutes(2))) func twoReadingsInARowChangeTheLook() async throws {
    #expect(try await looks(after: [2, 140, 140]) == [.calm, .calm, .overloaded])
    #expect(try await looks(after: [140, 2, 2]) == [.overloaded, .overloaded, .calm])
}

@Test(.timeLimit(.minutes(2))) func twoReadingsThatDisagreeDoNotChangeTheLook() async throws {
    #expect(try await looks(after: [2, 70, 140, 70, 70]) == [.calm, .calm, .calm, .calm, .busy])
}

@Test(.timeLimit(.minutes(2))) func noDataShowsAtOnceAndTheNextReadingEndsIt() async throws {
    #expect(try await looks(after: [2, nil, nil, nil, 140]) == [.calm, .noData, .overloaded])
}

/// The look follows the readings: to be told twice of one is not two of them.
@Test(.timeLimit(.minutes(2))) func oneReadingCountsOnce() async throws {
    let trial = try await EngineTrial(load: { $0 < .seconds(60) ? 2 : 140 })
    var rule = IconRule()
    for change in await trial.told(in: .seconds(59)) { await rule.follow(change, of: trial.engine) }
    _ = await trial.told(in: .seconds(1))

    for _ in 0..<3 { await rule.follow(.load, of: trial.engine) }

    #expect(rule.icon.look == .calm)
    #expect(await trial.engine.now?.load.level == .overloaded)
}

/// The icon after a minute on a Mac that is changed so.
private func icon(
    load: Double? = 2, changing: @escaping (inout Mac) -> Void
) async throws -> MenuBarIcon {
    let trial = try await EngineTrial(load: { _ in load }, changing: changing)
    var rule = IconRule()
    for change in await trial.told(in: .seconds(60)) {
        await rule.follow(change, of: trial.engine)
    }
    return rule.icon
}

@Test func aViewAtWarnGivesTheMark() async throws {
    let disk = try await icon {
        $0.disk = PretendReader(Disk(bytes: 100_000, freeBytes: 4_000))
    }
    #expect(disk == MenuBarIcon(look: .calm, isMarked: true))
}

/// With no data no view has a state, so none holds a *warn* (plan 12, D13): the unlit lantern stands alone.
@Test(.timeLimit(.minutes(2))) func withNoDataTheIconCarriesNoDot() async throws {
    let battery = try await icon(load: nil) {
        $0.battery = PretendReader(
            Battery(cycles: 900, capacityPercent: 60, condition: "Service Recommended"))
    }
    #expect(battery == MenuBarIcon(look: .noData, isMarked: false))
}

@Test(.timeLimit(.minutes(2))) func watchAloneGivesNoMark() async throws {
    // Three views at once: the load, the disk and the memory.
    let trial = try await EngineTrial(
        load: { _ in 140 },
        changing: {
            $0.disk = PretendReader(Disk(bytes: 100_000, freeBytes: 8_000))
            $0.pressure = PretendReader(.warning)
        })
    var rule = IconRule()
    for change in await trial.told(in: .seconds(60)) {
        await rule.follow(change, of: trial.engine)
    }

    for view in [Topic.load, .disk, .health] {
        #expect(await trial.engine.overview.status(of: view) == .watch)
    }
    #expect(rule.icon == MenuBarIcon(look: .overloaded, isMarked: false))
}

@Test(.timeLimit(.minutes(2))) func theMarkGoesWhenTheWarningIsOver() async throws {
    let free = Mutex(0)
    let trial = try await EngineTrial(changing: {
        $0.disk = PretendReader { Disk(bytes: 100_000, freeBytes: free.withLock(\.self)) }
    })
    var rule = IconRule()
    var marks: [Bool] = []
    for bytes in [1_000, 50_000] {
        free.withLock { $0 = bytes }
        for change in await trial.told(in: .seconds(3_600)) {
            await rule.follow(change, of: trial.engine)
        }
        marks.append(rule.icon.isMarked)
    }

    #expect(marks == [true, false])
}

@Test func voiceOverSaysTheLook() {
    let labels = IconLook.allCases.map { MenuBarIcon(look: $0, isMarked: false).label }
    #expect(
        labels == [
            "Lantern, load calm", "Lantern, load busy", "Lantern, overloaded",
            "Lantern, no data yet",
        ])
}

@Test func voiceOverSaysTheMarkAfterTheLook() {
    let labels = IconLook.allCases.map { MenuBarIcon(look: $0, isMarked: true).label }
    #expect(
        labels == [
            "Lantern, load calm, warning", "Lantern, load busy, warning",
            "Lantern, overloaded, warning",
            "Lantern, no data yet, warning",
        ])
}
