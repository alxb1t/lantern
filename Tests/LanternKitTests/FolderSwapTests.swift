import Darwin
import Foundation
import Testing

@testable import LanternKit

/// A program that writes in a scanned place can put a link where a folder was, between the moment the walk sees the
/// folder and the moment it opens it. What is behind the link is not in the place.
@Test func aFolderSwappedForALinkAsTheWalkEntersItIsNotListed() throws {
    let tree = try FolderTree()
    try tree.write(1, bytesTo: "warp/shuttle/thread")
    try tree.write(1, bytesTo: "elsewhere/bobbin")
    var listed: [String] = []

    let swapAsItIsEntered: (FTSENT) -> Bool = { entry in
        listed.append(entry.name)
        if entry.kind == FTS_D, entry.name == "shuttle" {
            try? FileManager.default.removeItem(atPath: "\(tree.path)/warp/shuttle")
            try? FileManager.default.createSymbolicLink(
                atPath: "\(tree.path)/warp/shuttle",
                withDestinationPath: "\(tree.path)/elsewhere")
        }
        return true
    }

    let end = FolderWalk.through(
        "\(tree.path)/warp", goesOn: { true }, visit: swapAsItIsEntered)

    #expect(end == .done)
    #expect(listed.contains("shuttle"))
    #expect(!listed.contains("bobbin"))
}
