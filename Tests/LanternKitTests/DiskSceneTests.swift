import Foundation
import LanternPretend
import Testing

@testable import LanternKit

// The words of the Disk view: those of each scene against the rows of its frame, and against the table here.

/// What a frame of Disk writes. An element that a frame does not have is nothing here.
private struct Frame {
    private let page: String

    init(_ scene: DiskScene) throws {
        let file = designFolder.appending(path: "html/\(scene.frame).dark.html")
        let page = try String(contentsOf: file, encoding: .utf8)
        // The sidebar is the window's: `WindowContentTests`.
        let start = try #require(page.range(of: "<main ")).lowerBound
        let end = try #require(page.range(of: "</main>")).lowerBound
        self.page = String(
            page[start..<end].replacing(/<svg .*?<\/svg>/.dotMatchesNewlines(), with: ""))
    }

    /// The words of a piece of the page, each element's for itself.
    private static func words(_ piece: Substring) -> [String] {
        piece.split(separator: /<[^>]*>/).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private func first(_ pattern: Regex<(Substring, Substring)>) -> String? {
        page.firstMatch(of: pattern).map { String($0.1) }
    }

    /// The read time of the header.
    var header: String? { first(/font-size: 11px; color: #A6B2C7">([^<]*)</) }
    /// The large number and the words beside it.
    var figure: [String] {
        let pattern = /font-size: 40px[^>]*>([^<]*)<\/span><span[^>]*>([^<]*)</
        return page.firstMatch(of: pattern).map { [String($0.1), String($0.2)] } ?? []
    }
    var greyNote: String? { first(/>(Grey sizes [^<]*)</) }
    var notAllowedLine: String? { first(/>(macOS has not let [^<]*)</) }
    /// Each entry of the key of the panel: its name and its size.
    var key: [[String]] {
        page.matches(of: /<span style="color: #A6B2C7">([^<]*)<\/span><span>([^<]*)<\/span>/)
            .map { [String($0.1), String($0.2)] }
    }
    /// What the pointer shows over each block of the lower bar.
    var tooltips: [String] { page.matches(of: /<div title="([^"]*)"/).map { String($0.1) } }
    var spoken: String? { first(/<div role="img" aria-label="([^"]*)"/) }

    /// The rows of a table, the row of its headers first: in each cell the words of each of its elements.
    private func table(_ number: Int) -> [[[String]]] {
        let tables = page.matches(of: /<table .*?<\/table>/.dotMatchesNewlines()).map(\.output)
        guard tables.indices.contains(number) else { return [] }
        return tables[number].matches(of: /<tr>.*?<\/tr>/.dotMatchesNewlines()).map { row in
            row.output.matches(of: /<t[hd] [^>]*>(.*?)<\/t[hd]>/.dotMatchesNewlines())
                .map { Self.words($0.1) }
        }
    }
    var places: [[[String]]] { table(0) }
    var projects: [[[String]]] { table(1) }

    var count: String? { first(/>Dependency folders<\/span><span[^>]*>([^<]*)</) }
    /// The two sorts, and which of them is pressed.
    var sorts: [String] {
        page.matches(of: /aria-pressed="(true|false)"[^>]*>([^<]*)</)
            .map { "\($0.2) \($0.1)" }
    }
    var more: String? { first(/>(Show [0-9]+ more)</) }
    var message: String? { first(/>(No [^<]*\.)</) }
    var buttons: [String] {
        ["Rescan", DiskContent.openSettingsTitle, DiskContent.settingsTitle].filter {
            page.contains(">\($0)</")
        }
    }
}

@Test(arguments: DiskScene.allCases)
func theViewSaysTheWordsOfItsFrame(scene: DiskScene) throws {
    let content = scene.content
    let frame = try Frame(scene)

    #expect(content.header == frame.header)
    #expect(content.figure.map { [$0.number, $0.words] } == frame.figure)
    #expect(content.greyNote == frame.greyNote)
    #expect(content.notAllowedLine == frame.notAllowedLine)
    let panel = try #require(content.panel)
    #expect(panel.key.map { [$0.title, $0.size] } == frame.key)
    #expect(panel.parts.map(\.tooltip) == frame.tooltips)
    // The frames of a Mac without a scan say nothing of their bar to VoiceOver.
    if let spoken = frame.spoken { #expect(panel.spoken == spoken) }

    // The headers, and then a row for each place. Beside the words of a row a frame has its buttons.
    let isScanning = content.isScanning
    let titles = content.columnTitles.filter { !$0.isEmpty }
    #expect(frame.places.first?.flatMap(\.self) == titles)
    #expect(
        content.places.map { place in
            let row = [[place.name, place.path], [place.size], [place.used]]
            let last = isScanning ? place.read : place.offersSettings ? "settings" : ""
            return (row + [[last]]).map { $0.filter { !$0.isEmpty } }
        }
            == frame.places.dropFirst().map { row in
                row.map { $0 == [DiskContent.openSettingsTitle] ? ["settings"] : $0 }
            })

    let dependencies = content.dependencies
    #expect(dependencies?.count == frame.count)
    #expect(dependencies?.message == frame.message)
    #expect(dependencies?.more == frame.more)
    let rows = dependencies?.rows ?? []
    let projects = rows.map { [[$0.name, $0.shownPath], [$0.folders], [$0.size], [$0.touched]] }
    #expect(projects == Array(frame.projects.dropFirst()))
    if !rows.isEmpty {
        #expect(
            frame.projects.first?.flatMap(\.self) == DiskContent.Dependencies.columnTitles)
        #expect(
            DiskSort.allCases.map { "\($0.name) \($0 == dependencies?.sort)" } == frame.sorts)
    }
    #expect(
        frame.buttons
            == [DiskContent.rescanTitle]
            + (content.places.contains(where: \.offersSettings)
                ? [DiskContent.openSettingsTitle] : [])
            + (dependencies?.offersSettings == true ? [DiskContent.settingsTitle] : []))
}

/// What the rows of the frames do not hold, and the two scenes that no frame shows.
@Test func thePretendScenesHaveTheHeadersTheSizesAndTheRowsOfThisTable() throws {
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
    // A project deep in its code folder, shown in the short list: the smallest window cuts its path.
    #expect(
        crowded.dependencies?.rows.map(\.shownPath).contains("~/Code/…/loom-pattern-editor") == true
    )
    #expect(crowded.dependencies?.count == "250 in 19 projects")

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
