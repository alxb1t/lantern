import LanternPretend
import Testing

@testable import LanternKit

@Test func thePretendScenesSayWhatTheirFramesSay() throws {
    let scanned = DiskScene.scanned.content
    #expect(scanned.header == "Scanned today 09:12")
    #expect(scanned.panel?.key.map(\.size) == ["70 GB", "304 GB", "86 GB"])
    #expect(
        scanned.places.map(\.used) == [
            "today", "today", "3 days ago", "4 months ago", "yesterday", "2 weeks ago",
            "5 months ago",
        ])
    #expect(scanned.dependencies?.count == "250 in 19 projects")
    #expect(scanned.dependencies?.rows.map(\.name) == ["harbour", "Northwind", "atlas"])
    #expect(scanned.dependencies?.more == "Show 16 more")

    let scanning = DiskScene.scanning.content
    #expect(scanning.header == "Scanning, 3 of 7 places")
    #expect(scanning.greyNote == "Grey sizes are from 09:12, until each folder is read again.")
    #expect(scanning.places.map(\.read).prefix(4) == ["14:31", "14:31", "14:31", "reading"])
    #expect(scanning.dependencies?.rows.map(\.name) == ["Coursework", "Northwind", "lighthouse"])
    #expect(scanning.dependencies?.rows.map(\.touched)[0] == "8 months ago")

    #expect(DiskScene.firstScan.content.places.map(\.read)[0] == "13:45")
    #expect(DiskScene.notAllowed.content.panel?.key.map(\.size) == ["64 GB", "310 GB", "86 GB"])
    #expect(DiskScene.notAllowed.content.places.last?.place == .downloads)
    #expect(DiskScene.notScanned.content.header == "Not scanned yet")
    #expect(
        DiskScene.noCodeFolders.content.dependencies?.message == "No code folders are set.")

    let crowded = DiskScene.crowded
    #expect(crowded.panel?.key.last?.word == "watch")
    #expect(crowded.places.last?.size == "not allowed")
    #expect(crowded.places.contains { $0.used == "10 months ago" && $0.isOld })

    // What no frame shows either: the rows of what is not on this Mac, the place with the longest path among them.
    let elsewhere = DiskScene.elsewhere
    #expect(elsewhere.places.filter(\.isElsewhere).map(\.place) == [.docker])
    #expect(elsewhere.dependencies?.elsewhere.map(\.name) == ["~/Work"])
    #expect(elsewhere.dependencies?.rows.isEmpty == false)
}

@Test func theSceneOfWhatWasNotReadHasAPlaceAndACodeFolder() {
    let scene = DiskScene.notRead

    #expect(scene.places.filter { $0.note != nil }.map(\.place) == [.docker])
    #expect(scene.dependencies?.cutOff.map(\.name) == ["~/Work"])
    #expect(scene.notAllowedLine == nil)
}
