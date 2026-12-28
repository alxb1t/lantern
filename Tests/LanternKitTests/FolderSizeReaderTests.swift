import Foundation
import LanternKit
import Testing

extension FolderTree {
    fileprivate func read(_ name: String = "") -> FolderSize? {
        FtsFolderSizeReader().read(name.isEmpty ? path : "\(path)/\(name)").value
    }
}

@Test func aFolderTakesWhatAllBelowItTakesOnDisk() throws {
    let tree = try FolderTree()
    try tree.write(1, bytesTo: "one")
    try tree.write(70_000, bytesTo: "warp/thread")
    try tree.write(5_000, bytesTo: "warp/weft/.hidden")

    let bytes = try tree.bytesOnDisk(
        of: ".", "one", "warp", "warp/thread", "warp/weft", "warp/weft/.hidden")
    #expect(bytes > 75_001)
    #expect(tree.read() == FolderSize(bytes: bytes, refused: 0))
}

@Test func aFileWithSeveralLinksIsCountedOnce() throws {
    let tree = try FolderTree()
    try tree.write(70_000, bytesTo: "warp/thread")
    try tree.write(70_000, bytesTo: "warp/other")
    try FileManager.default.linkItem(
        atPath: "\(tree.path)/warp/thread", toPath: "\(tree.path)/again")

    let bytes = try tree.bytesOnDisk(of: ".", "warp", "warp/thread", "warp/other")
    #expect(tree.read() == FolderSize(bytes: bytes, refused: 0))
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

    let bytes = try tree.bytesOnDisk(of: ".", "folder", "file", "round")
    #expect(tree.read() == FolderSize(bytes: bytes, refused: 0))
}

@Test func aFileIsCountedWithoutBeingOpened() throws {
    let tree = try FolderTree()
    try tree.write(70_000, bytesTo: "secret")
    try tree.close("secret")

    #expect(
        try tree.read() == FolderSize(bytes: tree.bytesOnDisk(of: ".", "secret"), refused: 0))
}

@Test func whatIsRefusedBelowAFolderIsNotInItsSize() throws {
    let tree = try FolderTree()
    try tree.write(5_000, bytesTo: "open/thread")
    try tree.write(70_000, bytesTo: "closed/thread")
    try tree.write(70_000, bytesTo: "open/closed/thread")
    try tree.close("closed")
    try tree.close("open/closed")

    #expect(
        try tree.read()
            == FolderSize(bytes: tree.bytesOnDisk(of: ".", "open", "open/thread"), refused: 2))
}

@Test func aFolderThatCannotBeOpenedIsToldFromAnEmptyOne() throws {
    let tree = try FolderTree()
    for name in ["empty", "closed"] {
        try FileManager.default.createDirectory(
            atPath: "\(tree.path)/\(name)", withIntermediateDirectories: false)
    }
    try tree.close("closed")

    #expect(try tree.read("empty") == FolderSize(bytes: tree.bytesOnDisk(of: "empty"), refused: 0))
    #expect(tree.read("closed") == nil)
    #expect(tree.read("missing") == nil)
}
