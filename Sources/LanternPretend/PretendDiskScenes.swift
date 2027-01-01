import Foundation
import LanternKit

/// The states of the Disk view that the design has a frame of, each with the figures of its frame.
public enum DiskScene: String, CaseIterable, Sendable {
    case scanned, scanning
    case firstScan = "first-scan"
    case notAllowed = "not-allowed"
    case notScanned = "not-scanned"
    case noCodeFolders = "no-code-folders"

    /// That of the file, without the appearance.
    public var frame: String { "disk-\(rawValue)" }

    /// The state of the frame of the window round the view.
    public var overview: Overview { PopoverScene.normal.overview }

    /// The frame of the scan has the projects by time untouched.
    public var sort: DiskSort { self == .scanning ? .untouched : .size }

    /// The place under the pointer.
    public var pointed: KnownPlace? { self == .scanned ? .ollamaModels : nil }

    public var content: DiskContent {
        DiskContent(
            state, now: Self.now, home: Mac.pretendHome, sort: sort, clock: PopoverScene.clock)
    }

    /// What no frame shows, for the smallest window: a disk at *watch*, a place that is not allowed, and one that is
    /// large and was last used months ago. These are the longest words that the columns and the key have.
    public static var crowded: DiskContent {
        var state = DiskScene.notAllowed.state
        state.disk = .read(Disk(bytes: 460_000_000_000, freeBytes: 40_000_000_000))
        state.last?.places[.ollamaModels] = old
        // A project deep in its code folder, with a long name: its path is cut, and its name is whole.
        if let place = state.last?.projects.firstIndex(where: { $0.name == "lighthouse" }) {
            state.last?.projects[place] = DependencyProject(
                path: "\(Mac.pretendHome)/Code/clients/northern-mills/loom-pattern-editor",
                folders: 4, bytes: 5_400_000_000, lastTouched: now - 95 * 86_400)
        }
        return DiskContent(state, now: now, home: Mac.pretendHome, clock: PopoverScene.clock)
    }

    /// The same while a scan runs, which reads the large old place: the column `Read` is there, and its clock of 12
    /// hours writes the longest time.
    public static var crowdedScanning: DiskContent {
        var state = DiskScene.scanning.state
        state.last?.places[.ollamaModels] = old
        state.last?.places[.downloads] = PlaceReading(.notAllowed, date: now)
        let clock = ClockStyle(has24Hours: false, timeZone: PopoverScene.clock.timeZone)
        return DiskContent(state, now: now, home: Mac.pretendHome, clock: clock)
    }

    /// What no frame shows either: a known place and a code folder that are not on this Mac. The place is the one with
    /// the longest path.
    public static var elsewhere: DiskContent {
        var state = DiskScene.scanned.state
        let work = "\(Mac.pretendHome)/Work"
        state.codeFolders.append(work)
        state.last?.places[.docker] = PlaceReading(.notOnThisMac, date: now)
        state.last?.foldersElsewhere = [work]
        return DiskContent(state, now: now, home: Mac.pretendHome, clock: PopoverScene.clock)
    }

    /// What no frame shows either: a known place and a code folder that an error kept from being read to their ends.
    public static var notRead: DiskContent {
        var state = DiskScene.scanned.state
        let work = "\(Mac.pretendHome)/Work"
        state.codeFolders.append(work)
        state.last?.places[.docker] = PlaceReading(.notRead, date: now)
        state.last?.foldersCutOff = [work]
        return DiskContent(state, now: now, home: Mac.pretendHome, clock: PopoverScene.clock)
    }

    /// A large place that was last used ten months ago.
    private static let old = PlaceReading(
        .read(FolderUse(bytes: 10_000_000_000, lastUsed: now - 310 * 86_400)), date: now)

    public static let now = PopoverScene.date((14, 32, 0))

    public var state: DiskState {
        var state = DiskState(
            disk: .read(Disk(bytes: 460_000_000_000, freeBytes: 86_000_000_000)),
            codeFolders: ["\(Mac.pretendHome)/Code"])
        let scanned = PopoverScene.date((9, 12, 0))
        var last = DiskScan(
            start: scanned - 60, end: scanned, places: Self.places(at: scanned),
            projects: Self.projects)
        switch self {
        case .scanned: break
        case .scanning:
            state.progress = Self.progress(at: PopoverScene.date((14, 31, 0)))
        case .firstScan:
            state.progress = Self.progress(at: PopoverScene.date((13, 45, 0)))
            return state
        case .notAllowed:
            last.places[.downloads] = PlaceReading(.notAllowed, date: scanned)
        case .notScanned: return state
        case .noCodeFolders:
            state.codeFolders = []
            last = DiskScan(start: last.start, end: last.end, places: last.places, projects: [])
        }
        state.last = last
        return state
    }

    /// Three places are read, and the fourth is being read.
    private static func progress(at date: Date) -> ScanProgress {
        let read = places(at: date)
        return ScanProgress(
            order: KnownPlace.allCases,
            read: read.filter { [.toolCaches, .appCaches, .docker].contains($0.key) },
            reading: .ollamaModels)
    }

    private static func places(at date: Date) -> [KnownPlace: PlaceReading] {
        // The bytes, and how many days ago it was last used.
        let figures: [KnownPlace: (Int, Int)] = [
            .toolCaches: (21_000_000_000, 0), .appCaches: (18_000_000_000, 0),
            .docker: (12_000_000_000, 3), .ollamaModels: (10_000_000_000, 125),
            .downloads: (5_800_000_000, 1), .npmCache: (2_200_000_000, 15),
            .goModules: (800_000_000, 155),
        ]
        return figures.mapValues { bytes, days in
            PlaceReading(
                .read(FolderUse(bytes: bytes, lastUsed: now - Double(days) * 86_400)), date: date)
        }
    }

    /// 250 folders in 19 projects: those of the frames, and 14 that no short list shows.
    private static let projects: [DependencyProject] = {
        func project(_ name: String, _ folders: Int, _ bytes: Int, days: Int) -> DependencyProject {
            DependencyProject(
                path: "\(Mac.pretendHome)/Code/\(name)", folders: folders, bytes: bytes,
                lastTouched: now - Double(days) * 86_400)
        }
        let named = [
            project("harbour", 171, 11_200_000_000, days: 0),
            project("Northwind", 12, 2_800_000_000, days: 155),
            project("atlas", 13, 2_700_000_000, days: 3),
            project("Coursework", 6, 800_000_000, days: 245),
            project("lighthouse", 4, 400_000_000, days: 95),
        ]
        let others = (1...14).map { number in
            project(
                "loom-\(number)", number <= 2 ? 4 : 3, 100_000_000 * number, days: 4 * number)
        }
        return named + others
    }()
}
