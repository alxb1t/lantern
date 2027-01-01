import Darwin
import Foundation
import Testing

@testable import LanternKit

/// A scanner that is told that every folder lies elsewhere. No test can make such a folder: only macOS and a server
/// can.
private func scanner(_ whereabouts: Whereabouts) -> FtsFolderScanner {
    FtsFolderScanner(whereabouts: { _ in whereabouts })
}

/// `SF_DATALESS` is the flag of a folder whose list is not on the Mac, `MNT_LOCAL` that of a volume of the Mac itself.
@Test(arguments: [
    (UInt32(0), UInt32(MNT_LOCAL), false),
    (UInt32(SF_DATALESS), UInt32(MNT_LOCAL), true),
    (UInt32(0), UInt32(0), true),
])
func whatIsElsewhereIsToldByTheFlags(file: UInt32, volume: UInt32, isElsewhere: Bool) {
    #expect(Whereabouts(fileFlags: file, volumeFlags: volume).isElsewhere == isElsewhere)
}

@Test func aFolderOfTheTestsOwnIsOnThisMac() throws {
    let tree = try FolderTree()

    #expect(!Whereabouts.of(tree.path).isElsewhere)
    #expect(!Whereabouts.of("\(tree.path)/missing").isElsewhere)
    #expect(!FtsFolderScanner().isElsewhere(tree.path))
}

/// Nothing opens it, neither a walk nor a look at its list.
@Test(arguments: [
    Whereabouts(isDataless: true), Whereabouts(isOnALocalVolume: false),
])
func aRootThatIsNotOnThisMacIsNotOpened(whereabouts: Whereabouts) throws {
    let tree = try FolderTree()
    try tree.write(1, bytesTo: "looms/loom/node_modules/thread")
    let looms = "\(tree.path)/looms"
    var asked = 0
    func goesOn() -> Bool {
        asked += 1
        return true
    }
    let away = scanner(whereabouts)

    #expect(away.isElsewhere(looms))
    #expect(away.measure(looms, goesOn: goesOn) == .notOnThisMac)
    #expect(away.projects(in: looms, goesOn: goesOn) == [])
    #expect(!away.opens(looms))
    // No walk began: a walk asks before it does anything.
    #expect(asked == 0)
}

@Test func theSizeOfAFolderElsewhereIsNotRead() throws {
    let tree = try FolderTree()
    try tree.write(1, bytesTo: "thread")
    let reader = FtsFolderSizeReader(scanner: scanner(Whereabouts(isDataless: true)))

    #expect(reader.read(tree.path).value == nil)
}
