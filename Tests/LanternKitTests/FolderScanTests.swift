import Foundation
import LanternKit
import Testing

extension FolderTree {
    fileprivate func full(_ name: String) -> String {
        name.isEmpty ? path : "\(path)/\(name)"
    }

    fileprivate func measure(_ name: String = "") -> FolderAnswer? {
        FtsFolderScanner().measure(full(name)) { true }
    }

    fileprivate func use(_ name: String = "") -> FolderUse? {
        if case .read(let use) = measure(name) { use } else { nil }
    }
}

/// Days in the past, in whole seconds.
private func day(_ number: Int) -> Date {
    Date(timeIntervalSince1970: 1_700_000_000 + Double(number) * 86_400)
}

@Test func aMeasuredFolderTakesWhatDuCounts() throws {
    let tree = try FolderTree()
    try tree.write(70_000, bytesTo: "warp/thread")
    try tree.write(5_000, bytesTo: "warp/weft/.hidden")

    let bytes = try tree.bytesOnDisk(
        of: ".", "warp", "warp/thread", "warp/weft", "warp/weft/.hidden")
    #expect(tree.use()?.bytes == bytes)
    #expect(tree.use()?.refused == 0)
}

@Test func aFolderWasLastUsedWhenOneOfItsFilesWasLastReadOrChanged() throws {
    let tree = try FolderTree()
    try tree.write(1, bytesTo: "warp/read")
    try tree.write(1, bytesTo: "warp/changed")
    try tree.date("warp/read", used: day(3), changed: day(1))
    try tree.date("warp/changed", used: day(1), changed: day(2))
    // The dates of a folder say nothing: a look into it changes them.
    try tree.date("warp", day(9))

    #expect(tree.use()?.lastUsed == day(3))
    try tree.date("warp/changed", used: day(1), changed: day(4))
    try tree.date("warp", day(9))
    #expect(tree.use()?.lastUsed == day(4))
}

@Test func nothingWasUsedLaterThanNow() throws {
    let tree = try FolderTree()
    try tree.write(1, bytesTo: "thread")
    try tree.date("thread", Date() + 86_400)

    let used = try #require(tree.use()?.lastUsed)
    #expect(used <= Date())
    #expect(used > Date() - 3600)
}

@Test func aFolderWithoutAFileWasNeverUsed() throws {
    let tree = try FolderTree()
    try tree.makeFolder("warp/weft")

    #expect(tree.use()?.lastUsed == nil)
    #expect(try tree.use()?.bytes == tree.bytesOnDisk(of: ".", "warp", "warp/weft"))
}

@Test func aMeasuredFileWithSeveralLinksIsCountedOnce() throws {
    let tree = try FolderTree()
    try tree.write(70_000, bytesTo: "warp/thread")
    try FileManager.default.linkItem(
        atPath: "\(tree.path)/warp/thread", toPath: "\(tree.path)/again")

    #expect(try tree.use()?.bytes == tree.bytesOnDisk(of: ".", "warp", "warp/thread"))
}

@Test func aLinkIsNotFollowed() throws {
    let elsewhere = try FolderTree()
    try elsewhere.write(70_000, bytesTo: "thread")
    let tree = try FolderTree()
    try FileManager.default.createSymbolicLink(
        atPath: "\(tree.path)/folder", withDestinationPath: elsewhere.path)
    try FileManager.default.createSymbolicLink(
        atPath: "\(tree.path)/file", withDestinationPath: "\(elsewhere.path)/thread")
    try FileManager.default.createSymbolicLink(
        atPath: "\(tree.path)/round", withDestinationPath: ".")

    #expect(try tree.use()?.bytes == tree.bytesOnDisk(of: ".", "folder", "file", "round"))
    #expect(tree.use()?.refused == 0)
}

@Test func aFileIsCountedWithoutBeingOpened() throws {
    let tree = try FolderTree()
    try tree.write(70_000, bytesTo: "secret")
    try tree.close("secret")

    #expect(try tree.use()?.bytes == tree.bytesOnDisk(of: ".", "secret"))
    #expect(tree.use()?.refused == 0)
}

@Test func aFolderThatIsNotThereIsNotFound() throws {
    let tree = try FolderTree()
    try tree.write(1, bytesTo: "thread")

    #expect(tree.measure("missing") == .notFound)
    #expect(tree.measure("thread/below") == .notFound)
}

@Test func aFolderThatCannotBeOpenedIsNotAllowed() throws {
    let tree = try FolderTree()
    try tree.makeFolder("closed")
    try tree.close("closed")

    #expect(tree.measure("closed") == .notAllowed)
}

@Test func whatIsRefusedBelowAMeasuredFolderIsCounted() throws {
    let tree = try FolderTree()
    try tree.write(5_000, bytesTo: "open/thread")
    try tree.write(70_000, bytesTo: "closed/thread")
    try tree.write(70_000, bytesTo: "open/closed/thread")
    try tree.close("closed")
    try tree.close("open/closed")

    #expect(try tree.use()?.bytes == tree.bytesOnDisk(of: ".", "open", "open/thread"))
    #expect(tree.use()?.refused == 2)
}

/// A size of nothing would say that the place is empty.
@Test func aFolderOfWhichNothingCouldBeReadWhileSomethingWasRefusedIsNotAllowed() throws {
    let tree = try FolderTree()
    try tree.makeFolder("warp/open")
    try tree.write(70_000, bytesTo: "warp/closed/thread")
    try tree.close("warp/closed")

    #expect(tree.measure("warp") == .notAllowed)
}

@Test func aFileThatVanishesInTheWalkIsNoRefusal() throws {
    let tree = try FolderTree()
    try tree.write(1, bytesTo: "warp/weft/thread")
    var asked = 0

    let answer = FtsFolderScanner().measure(tree.path) {
        asked += 1
        // The walk has come to `weft`, and has not yet listed what is in it.
        if asked == 4 { try? FileManager.default.removeItem(atPath: "\(tree.path)/warp/weft") }
        return true
    }

    guard case .read(let use) = answer else {
        Issue.record("not read: \(String(describing: answer))")
        return
    }
    #expect(use.refused == 0)
}

@Test func aDateInTheFutureIsLeftOut() throws {
    let tree = try FolderTree()
    try tree.write(1, bytesTo: "warp/ahead")
    try tree.write(1, bytesTo: "warp/old")
    try tree.date("warp/ahead", used: day(2), changed: Date() + 86_400)
    try tree.date("warp/old", day(1))

    #expect(tree.use()?.lastUsed == day(2))
}

/// Says no from the given question on.
private final class Patience {
    private(set) var asked = 0
    private let limit: Int

    init(_ limit: Int) {
        self.limit = limit
    }

    func goesOn() -> Bool {
        asked += 1
        return asked < limit
    }
}

@Test(arguments: [1, 2, 20])
func aMeasureThatIsCutOffGivesNothing(limit: Int) throws {
    let tree = try FolderTree()
    for number in 0..<100 {
        try tree.write(1, bytesTo: "warp/thread\(number)")
    }
    let patience = Patience(limit)

    #expect(FtsFolderScanner().measure(tree.path, goesOn: patience.goesOn) == nil)
    // It ends at the first no.
    #expect(patience.asked == limit)
}

@Test func aFolderIsToldFromAFileAndFromALinkToOne() throws {
    let tree = try FolderTree()
    try tree.write(1, bytesTo: "warp/thread")
    try FileManager.default.createSymbolicLink(
        atPath: "\(tree.path)/round", withDestinationPath: "warp")
    let scanner = FtsFolderScanner()

    #expect(scanner.isFolder("\(tree.path)/warp"))
    #expect(!scanner.isFolder("\(tree.path)/warp/thread"))
    #expect(!scanner.isFolder("\(tree.path)/round"))
    #expect(!scanner.isFolder("\(tree.path)/missing"))
}
