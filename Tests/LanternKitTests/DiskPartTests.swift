import LanternPretend
import Testing

@testable import LanternKit

// Where the keyboard goes when what it is at goes from the Disk view (plan 14, R10-9).

/// The scanned scene with these projects.
private func content(
    _ scene: DiskScene = .scanned, projects: [DependencyProject]? = nil,
    codeFolders: [String]? = nil
) -> DiskContent {
    var state = scene.state
    if let projects { state.last?.projects = projects }
    if let codeFolders { state.codeFolders = codeFolders }
    return DiskContent(state, now: DiskScene.now, home: Mac.pretendHome, clock: PopoverScene.clock)
}

@Test func withDependencyFoldersFoundEveryPartOfDiskIsAStop() {
    for part in [DiskPart.places, .sortBy, .projects] {
        #expect(content().has(part), "\(part)")
        #expect(content().handover(from: part) == nil, "\(part)")
    }
}

@Test func whereNoDependencyFolderIsFoundTheKeyboardGoesFromTheProjectsAndTheSortToThePlaces() {
    let none = content(projects: [])

    #expect(!none.has(.sortBy))
    #expect(!none.has(.projects))
    #expect(none.handover(from: .projects) == .places)
    #expect(none.handover(from: .sortBy) == .places)
    #expect(none.handover(from: .places) == nil)
    // It is elsewhere, as at `Rescan` or in the sidebar: it is not taken from there.
    #expect(none.handover(from: nil) == nil)
}

/// With no code folder set there is the button `Settings` under the heading, and no switch.
@Test func withNoCodeFolderSetOnlyTheSortGoes() {
    let none = content(codeFolders: [])

    #expect(none.handover(from: .sortBy) == .places)
    #expect(none.handover(from: .projects) == nil)
}

@Test func beforeTheFirstScanThereIsNoHeadingAndOnlyThePlacesAreAStop() {
    let unscanned = content(.notScanned)

    #expect(unscanned.handover(from: .sortBy) == .places)
    #expect(unscanned.handover(from: .projects) == .places)
    #expect(unscanned.handover(from: .places) == nil)
}
