import Foundation
import Testing

@testable import LanternKit

/// 14:32 in Greenwich on 28 December, a full minute.
private let now = Date(timeIntervalSince1970: 1_798_468_320)
private let clock = ClockStyle(has24Hours: true, timeZone: .gmt)
private let day = 86_400.0

private func read(_ bytes: Int, used: Double? = 0, at date: Date = now) -> PlaceReading {
    PlaceReading(
        .read(FolderUse(bytes: bytes, lastUsed: used.map { now - $0 * day })), date: date)
}

private func scan(
    end: Date = now, places: [KnownPlace: PlaceReading] = [:],
    projects: [DependencyProject] = []
) -> DiskScan {
    DiskScan(start: end - 60, end: end, places: places, projects: projects)
}

private func project(_ name: String, gigabytes: Double, days: Double?, folders: Int = 1)
    -> DependencyProject
{
    DependencyProject(
        path: "/Users/loom/Code/\(name)", folders: folders, bytes: Int(gigabytes * 1e9),
        lastTouched: days.map { now - $0 * day })
}

private func content(
    free: Int = 86_000_000_000, disk: Answer<Disk>? = nil,
    codeFolders: [String] = ["/Users/loom/Code"], last: DiskScan? = nil,
    progress: ScanProgress? = nil, sort: DiskSort = .size, isLong: Bool = false,
    copied: String? = nil
) -> DiskContent {
    let state = DiskState(
        disk: disk ?? .read(Disk(bytes: 460_000_000_000, freeBytes: free)),
        codeFolders: codeFolders, last: last, progress: progress)
    return DiskContent(
        state, now: now, home: "/Users/loom", sort: sort, isLong: isLong, copied: copied,
        clock: clock)
}

private func names(_ content: DiskContent) -> [String] { content.places.map(\.name) }

@Test func theNumbersAreThoseOfTheDisk() {
    let shown = content(disk: .read(Disk(bytes: 494_400_000_000, freeBytes: 91_000_000_000)))
    #expect(shown.figure == DiskContent.Figure(number: "91 GB", words: "free of 494 GB"))
}

@Test func aFolderOfTenMillionKilobytesReadsElevenGigabytes() {
    let last = scan(places: [.toolCaches: read(10_765_572 * 1024)])
    #expect(content(last: last).places[0].size == "11.0 GB")
}

@Test func withoutAReadingThereIsAWordAndNoPanel() {
    let waiting = content(disk: .notReadYet)
    #expect(waiting.figure == nil)
    #expect(waiting.panel == nil)
    #expect(waiting.noFigure == "reading")
    #expect(content(disk: .notAvailable).noFigure == "not available")
}

@Test func beforeTheFirstScanNothingHasASizeAndTheKeyReadsUsed() {
    let shown = content()
    #expect(shown.header == "Not scanned yet")
    #expect(shown.progress == nil)
    #expect(shown.panel?.key.map(\.title) == ["Used", "Free"])
    #expect(shown.panel?.key.map(\.size) == ["374 GB", "86 GB"])
    #expect(shown.panel?.parts == [])
    #expect(shown.panel?.spoken == "Disk: 374 GB used; 86 GB free")
    #expect(shown.places.map(\.place) == KnownPlace.allCases)
    #expect(shown.places.allSatisfy { $0.size.isEmpty && $0.used.isEmpty && $0.read.isEmpty })
    #expect(shown.places.map(\.path)[2] == "~/Library/…/com.docker.docker")
    #expect(shown.places.map(\.path)[6] == "~/go/pkg/mod")
    #expect(shown.places[0].fullPath == "/Users/loom/.cache")
    #expect(shown.dependencies == nil)
    #expect(shown.columnTitles == ["Known places", "Size", "Last used", ""])
}

@Test func theKeyAddsUpTheKnownPlacesAndAllElse() {
    let last = scan(places: [
        .toolCaches: read(21_000_000_000), .appCaches: read(18_000_000_000),
        .docker: read(12_000_000_000), .ollamaModels: read(10_000_000_000),
        .downloads: read(5_800_000_000), .npmCache: read(2_200_000_000),
        .goModules: read(800_000_000),
    ])
    let panel = content(last: last).panel
    #expect(panel?.key.map(\.title) == ["Known places", "Everything else", "Free"])
    #expect(panel?.key.map(\.size) == ["70 GB", "304 GB", "86 GB"])
    #expect(panel?.spoken == "Disk: 374 GB used, of which known places 70 GB; 86 GB free")
    #expect(
        panel?.parts.map(\.name) == [
            "Tool caches", "App caches", "Docker", "Ollama",
            "Downloads", "npm cache", "Go modules",
        ])
    #expect(panel?.parts.last?.tooltip == "Go modules, 0.8 GB")
    #expect(panel?.parts.map(\.place).first == .toolCaches)
}

@Test func everythingElseIsNeverBelowNothing() {
    let last = scan(places: [.toolCaches: read(400_000_000_000)])
    #expect(content(last: last).panel?.key.map(\.size) == ["400 GB", "0 GB", "86 GB"])
}

@Test(
    arguments: [(46_000_000_000, nil), (45_000_000_000, "watch"), (22_000_000_000, "warn")]
        as [(Int, String?)])
func aFullDiskShowsItsStateBesideFree(free: Int, word: String?) {
    let panel = content(free: free).panel
    #expect(panel?.key.last?.word == word)
    #expect(panel?.status.map { "\($0)" } == word)
}

@Test func thePlacesStandBySizeAndThenByNameWithTheOthersAtTheEnd() {
    let last = scan(places: [
        .toolCaches: read(0, used: nil), .appCaches: read(5_000),
        .docker: read(9_000), .ollamaModels: read(5_000),
        .downloads: PlaceReading(.notAllowed, date: now),
        .npmCache: PlaceReading(.notFound, date: now), .goModules: read(7_000, used: nil),
    ])
    let shown = content(last: last)
    #expect(
        names(shown) == [
            "Docker", "App caches", "Ollama models", "Go modules", "Tool caches",
            "npm cache", "Downloads",
        ])
    // Nothing in it takes room, or it has no file.
    #expect(shown.places[3].size == "0 GB" && shown.places[3].used == "empty")
    #expect(shown.places[4].size == "0 GB" && shown.places[4].used == "empty")
    #expect(shown.places[5].size == "not found" && shown.places[5].isNameSoft)
    #expect(!shown.places[5].hasButtons)
    #expect(shown.places[6].size == "not allowed" && shown.places[6].sign == .locked)
    #expect(shown.places[6].offersSettings && !shown.places[6].hasButtons)
    #expect(
        shown.notAllowedLine
            == "macOS has not let Lantern read this folder. Its size is counted in everything else."
    )
    #expect(shown.hasNotAllowed)
}

private let ages: [(Double, String)] = [
    (0, "today"), (1, "yesterday"), (2, "2 days ago"), (13, "13 days ago"), (14, "2 weeks ago"),
    (59, "8 weeks ago"), (60, "2 months ago"), (150, "5 months ago"), (729, "24 months ago"),
    (730, "2 years ago"),
]

@Test(arguments: ages)
func anAgeIsSaidInDaysOfTheCalendar(days: Double, words: String) {
    let last = scan(places: [.toolCaches: read(1_000_000_000, used: days)])
    #expect(content(last: last).places[0].used == words)
}

@Test func anHourBeforeMidnightIsYesterday() {
    // 15 hours before 14:32 is 23:32 of the day before.
    let last = scan(places: [.toolCaches: read(1_000_000_000, used: 15.0 / 24)])
    #expect(content(last: last).places[0].used == "yesterday")
}

@Test func whatIsOldAndLargeStandsOut() {
    let last = scan(
        places: [
            .toolCaches: read(5_000_000_000, used: 90), .appCaches: read(5_000_000_000, used: 89),
            .docker: read(4_999_999_999, used: 200),
        ],
        projects: [
            project("a", gigabytes: 1, days: 90), project("b", gigabytes: 0.9, days: 200),
            project("c", gigabytes: 2, days: 89),
        ])
    let shown = content(last: last)
    #expect(shown.places.filter(\.isOld).map(\.name) == ["Tool caches"])
    #expect(shown.dependencies?.rows.filter(\.isOld).map(\.name) == ["a"])
}

@Test func theHeaderSaysWhenTheScanEnded() {
    #expect(content(last: scan(end: now - 5 * 3600 - 20 * 60)).header == "Scanned today 09:12")
    #expect(content(last: scan(end: now - day)).header == "Scanned yesterday 14:32")
    #expect(content(last: scan(end: now - 7 * day)).header == "Scanned 21 Dec 14:32")
}

@Test func whileItScansEachRowSaysWhereItStands() {
    let order = KnownPlace.allCases
    let last = scan(
        end: now - 3600,
        places: Dictionary(
            uniqueKeysWithValues: order.map {
                ($0, read(Int(8 - order.firstIndex(of: $0)!) * 1_000_000_000))
            }))
    let progress = ScanProgress(
        order: order,
        read: [.toolCaches: read(9_000_000_000), .appCaches: read(1), .docker: read(6)],
        reading: .ollamaModels)
    let shown = content(last: last, progress: progress)
    #expect(shown.header == "Scanning, 3 of 7 places")
    #expect(shown.isScanning)
    #expect(shown.progress == 3.0 / 7)
    #expect(shown.greyNote == "Grey sizes are from 13:32, until each folder is read again.")
    #expect(shown.columnTitles == ["Known places", "Size", "Last used", "Read"])
    // Nothing changes its place.
    #expect(shown.places.map(\.place) == order)
    #expect(
        shown.places.map(\.sign) == [.read, .read, .read, .reading, .waiting, .waiting, .waiting])
    #expect(
        shown.places.map(\.read) == [
            "14:32", "14:32", "14:32", "reading", "waiting", "waiting",
            "waiting",
        ])
    #expect(shown.places.map(\.isSoft) == [false, false, false, true, true, true, true])
    #expect(shown.places[0].size == "9 GB")
    #expect(shown.places[4].size == "4 GB")
    #expect(shown.panel?.parts.map(\.isSoft).prefix(3) == [false, false, false])
}

@Test func oneThatIsRefusedInAScanGoesToTheEndAtOnce() {
    let last = scan(places: [.toolCaches: read(9_000), .appCaches: read(8_000)])
    let progress = ScanProgress(
        order: KnownPlace.allCases,
        read: [.toolCaches: PlaceReading(.notAllowed, date: now)], reading: .appCaches)
    let shown = content(last: last, progress: progress)
    #expect(shown.places.last?.place == .toolCaches)
    // Its button and its line wait for the end of the scan.
    #expect(shown.places.last?.offersSettings == false)
    #expect(shown.notAllowedLine == nil)
}

/// The lock is for one that this scan was refused: until then the row says where the scan stands.
@Test func oneThatTheLastScanWasRefusedSaysWhereTheNewOneStands() throws {
    let last = scan(places: [
        .toolCaches: read(9_000), .downloads: PlaceReading(.notAllowed, date: now),
    ])
    func row(reading: KnownPlace?, read: [KnownPlace: PlaceReading] = [:]) throws
        -> DiskContent.Place
    {
        let progress = ScanProgress(order: KnownPlace.allCases, read: read, reading: reading)
        let shown = content(last: last, progress: progress)
        return try #require(shown.places.first { $0.place == .downloads })
    }

    let waiting = try row(reading: .toolCaches)
    #expect(waiting.sign == .waiting && waiting.read == "waiting")
    #expect(waiting.size == "not allowed" && waiting.isSoft)
    let reading = try row(reading: .downloads)
    #expect(reading.sign == .reading && reading.read == "reading")
    let refused = try row(
        reading: .appCaches, read: [.downloads: PlaceReading(.notAllowed, date: now)])
    #expect(refused.sign == .locked && refused.size == "not allowed")
    // VoiceOver says when it was read, as for the others.
    #expect(refused.spoken == "Downloads, ~/Downloads, not allowed, read at 14:32")
    #expect(waiting.spoken == "Downloads, ~/Downloads, not allowed, waiting")
}

@Test func theFirstScanHasNoSizeForWhatIsNotReadAndNoGreyLine() {
    let progress = ScanProgress(
        order: KnownPlace.allCases, read: [.toolCaches: read(21_000_000_000, at: now - 47 * 60)],
        reading: .appCaches)
    let shown = content(progress: progress)
    #expect(shown.greyNote == nil)
    #expect(shown.panel?.key.map(\.title) == ["Used", "Free"])
    #expect(shown.places[0].size == "21 GB" && shown.places[0].read == "13:45")
    #expect(shown.places[1].size.isEmpty && shown.places[1].used.isEmpty)
    #expect(shown.dependencies == nil)
}

@Test func theLineIsFullWhileTheCodeFoldersAreRead() {
    let order = KnownPlace.allCases
    let progress = ScanProgress(
        order: order, read: Dictionary(uniqueKeysWithValues: order.map { ($0, read(1)) }))
    let shown = content(progress: progress)
    #expect(shown.header == "Scanning, 7 of 7 places")
    #expect(shown.progress == 1)
}

private let five = [
    project("atlas", gigabytes: 2.7, days: 3, folders: 13),
    project("harbour", gigabytes: 11.2, days: 0, folders: 171),
    project("Northwind", gigabytes: 2.8, days: 150, folders: 12),
    project("lighthouse", gigabytes: 0.4, days: 100, folders: 4),
    project("bare", gigabytes: 0.1, days: nil),
]

@Test func theProjectsStandBySizeAndTheFirstThreeShow() throws {
    let shown = try #require(content(last: scan(projects: five)).dependencies)
    #expect(shown.count == "201 in 5 projects")
    #expect(shown.rows.map(\.name) == ["harbour", "Northwind", "atlas"])
    #expect(shown.rows.map(\.folders) == ["171", "12", "13"])
    #expect(shown.rows.map(\.size) == ["11.2 GB", "2.8 GB", "2.7 GB"])
    #expect(shown.rows.map(\.touched) == ["today", "5 months ago", "3 days ago"])
    #expect(shown.rows.map(\.path)[0] == "/Users/loom/Code/harbour")
    #expect(shown.more == "Show 2 more")
    #expect(shown.message == nil)
}

@Test func byTimeUntouchedTheOldestComesFirstAndALongListShowsAll() throws {
    let shown = try #require(
        content(last: scan(projects: five), sort: .untouched, isLong: true).dependencies)
    #expect(shown.rows.map(\.name) == ["Northwind", "lighthouse", "atlas", "harbour", "bare"])
    #expect(shown.rows.last?.touched == "not available")
    #expect(shown.more == nil)
    #expect(shown.sort == .untouched)
}

@Test func oneProjectIsCountedAsOne() {
    let shown = content(last: scan(projects: [project("a", gigabytes: 1, days: 1, folders: 2)]))
    #expect(shown.dependencies?.count == "2 in 1 project")
    #expect(shown.dependencies?.more == nil)
}

@Test func anEmptyListSaysWhy() {
    let none = content(codeFolders: [], last: scan()).dependencies
    #expect(none?.message == "No code folders are set.")
    #expect(none?.offersSettings == true)
    #expect(none?.count == nil)
    let nothing = content(last: scan()).dependencies
    #expect(nothing?.message == "No dependency folders found.")
    #expect(nothing?.offersSettings == false)
    #expect(nothing?.count == nil)
}

@Test func theRowOfTheCopiedPathSaysSo() {
    let shown = content(copied: "/Users/loom/.npm")
    #expect(shown.places.filter(\.isCopied).map(\.place) == [.npmCache])
}

@Test func theStopsAreTheRowsAndWhatStandsUnderThem() {
    let shown = content(last: scan(projects: five))
    #expect(shown.placeStops == shown.places.map { DiskStop.place($0.place) })
    #expect(
        shown.projectStops == [
            .project("/Users/loom/Code/harbour"), .project("/Users/loom/Code/Northwind"),
            .project("/Users/loom/Code/atlas"), .showMore,
        ])
    #expect(content(codeFolders: [], last: scan()).projectStops == [.settings])
    #expect(content().projectStops == [])
}

@Test func aPressIsWhatStandsThere() {
    let last = scan(
        places: [.toolCaches: read(1), .downloads: PlaceReading(.notAllowed, date: now)],
        projects: five)
    let shown = content(last: last)
    #expect(
        shown.step(for: .place(.toolCaches), on: .finder) == .showInFinder("/Users/loom/.cache"))
    #expect(shown.step(for: .place(.toolCaches), on: .copy) == .copyPath("/Users/loom/.cache"))
    #expect(shown.step(for: .place(.downloads), on: .finder) == .openSystemSettings)
    #expect(shown.step(for: .showMore, on: .finder) == .showMore)
    #expect(shown.step(for: .project("/Users/loom/Code/harbour"), on: .finder) == nil)
}

@Test func aProjectSaysWhereItLiesFromTheHomeFolder() throws {
    let shown = try #require(content(last: scan(projects: five)).dependencies)
    let harbour = shown.rows[0]
    #expect(harbour.shownPath == "~/Code/harbour")
    #expect(harbour.spoken == "harbour, ~/Code/harbour, 171 folders, 11.2 GB, last touched today")
    #expect(harbour.path == "/Users/loom/Code/harbour")
}

@Test func aDeepProjectIsShownCutInTheMiddleAndSaidWhole() throws {
    let deep = projectAt("/Users/loom/Code/clients/northern-mills/shuttle")
    let row = try #require(content(last: scan(projects: [deep])).dependencies?.rows.first)
    #expect(row.shownPath == "~/Code/…/shuttle")
    #expect(
        row.spoken
            == "shuttle, ~/Code/clients/northern-mills/shuttle, 1 folder, 1 GB, last touched today")
}

@Test func aProjectOutsideTheHomeFolderHasItsFullPath() throws {
    let far = projectAt("/Volumes/Spare/looms/of-the-north/shuttle")
    let row = try #require(content(last: scan(projects: [far])).dependencies?.rows.first)
    #expect(row.shownPath == "/Volumes/Spare/…/shuttle")
    #expect(row.spoken.hasPrefix("shuttle, /Volumes/Spare/looms/of-the-north/shuttle, 1 folder"))
}

@Test func twoProjectsOfOneNameSayTwoSentences() throws {
    let two = [projectAt("/Users/loom/Code/weft"), projectAt("/Users/loom/Work/weft")]
    let rows = try #require(
        content(codeFolders: ["/Users/loom/Code", "/Users/loom/Work"], last: scan(projects: two))
            .dependencies
    ).rows
    #expect(rows.map(\.name) == ["weft", "weft"])
    #expect(rows.map(\.shownPath) == ["~/Code/weft", "~/Work/weft"])
    #expect(Set(rows.map(\.spoken)).count == 2)
}

private func projectAt(_ path: String) -> DependencyProject {
    DependencyProject(path: path, folders: 1, bytes: 1_000_000_000, lastTouched: now)
}

@Test func aPlaceSaysItsWholePathAndShowsItShortened() throws {
    let docker = try #require(content().places.first { $0.place == .docker })
    #expect(docker.path == "~/Library/…/com.docker.docker")
    #expect(docker.spoken == "Docker, ~/Library/Containers/com.docker.docker")
}
