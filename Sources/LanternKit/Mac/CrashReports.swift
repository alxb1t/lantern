import Foundation
import Synchronization

/// One crash of a program, by the report that macOS wrote of it.
public struct CrashReport: Codable, Equatable, Sendable {
    public enum Origin: String, Codable, Sendable {
        /// A program that ran as the user.
        case user
        case system
    }

    package let process: String
    package let date: Date
    package let origin: Origin

    public init(process: String, date: Date, origin: Origin) {
        self.process = process
        self.date = date
        self.origin = origin
    }
}

/// The crashes of the last days.
public struct Crashes: Equatable, Sendable {
    /// How many days are looked back.
    public static let days = 30

    /// The newest first.
    package let reports: [CrashReport]
    /// The paths of the folders and the reports that macOS did not let the app read: there may be more
    /// crashes than are listed. A folder that is empty, or not there, is not among them.
    package let unreadable: [String]

    public init(reports: [CrashReport], unreadable: [String]) {
        self.reports = reports
        self.unreadable = unreadable
    }
}

/// The crashes, from the two folders that macOS keeps reports in and the folders below them: it moves a
/// report into one of those later. Of each report the first line is read, and no more; one that was last changed
/// before the days that are looked back is not opened.
public struct CrashReportReader: Reader {
    private let folders: [(origin: CrashReport.Origin, url: URL)]
    private let now: @Sendable () -> Date
    private let opening: @Sendable (URL) throws -> FileHandle

    /// Reads the folders of this Mac.
    public init() {
        let reports = "Library/Logs/DiagnosticReports"
        self.init(
            user: FileManager.default.homeDirectoryForCurrentUser.appending(path: reports),
            system: URL(filePath: "/").appending(path: reports), now: { Date() })
    }

    public init(user: URL, system: URL, now: @escaping @Sendable () -> Date) {
        self.init(user: user, system: system, now: now) { try FileHandle(forReadingFrom: $0) }
    }

    /// For the tests: with what opens a report.
    init(
        user: URL, system: URL, now: @escaping @Sendable () -> Date,
        opening: @escaping @Sendable (URL) throws -> FileHandle
    ) {
        folders = [(.user, user), (.system, system)]
        self.now = now
        self.opening = opening
    }

    public func read() -> Reading<Crashes> {
        let start = now() - TimeInterval(Crashes.days * 86_400)
        var reports: [CrashReport] = []
        var unreadable: [String] = []
        for folder in folders {
            let found = files(below: folder.url)
            unreadable += found.unreadable
            for file in found.reports {
                // A report is written once, after its crash: one that was changed before has no crash of these days.
                if let changed = written(file), changed < start { continue }
                do {
                    if let report = try CrashReport(
                        file: file, origin: folder.origin, opening: opening),
                        report.date >= start
                    {
                        reports.append(report)
                    }
                } catch {
                    if !isMissing(error) { unreadable.append(file.path) }
                }
            }
        }
        let isRefused = folders.allSatisfy { unreadable.contains($0.url.path) }
        return Reading(
            isRefused
                ? nil
                : Crashes(
                    reports: reports.sorted { ($1.date, $0.process) < ($0.date, $1.process) },
                    unreadable: unreadable),
            how: "the first line of each file in DiagnosticReports")
    }
}

/// The reports in a folder and in all the folders below it, and the folders that cannot be read.
private func files(below folder: URL) -> (reports: [URL], unreadable: [String]) {
    var reports: [URL] = []
    var unreadable: [String] = []
    var folders = [folder]
    while let next = folders.popLast() {
        do {
            let entries = try FileManager.default.contentsOfDirectory(
                at: next,
                includingPropertiesForKeys: [
                    .isDirectoryKey, .isRegularFileKey, .contentModificationDateKey,
                ])
            for entry in entries {
                let kind = try? entry.resourceValues(forKeys: [.isDirectoryKey, .isRegularFileKey])
                if kind?.isDirectory == true {
                    folders.append(entry)
                } else if kind?.isRegularFile == true, entry.pathExtension == "ips" {
                    reports.append(entry)
                }
            }
        } catch {
            if !isMissing(error) { unreadable.append(next.path) }
        }
    }
    return (reports, unreadable)
}

/// When a file was last changed. Nothing when that is not said.
private func written(_ file: URL) -> Date? {
    try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
}

/// Whether a file or a folder is not there: never made, or cleared away while the others were read.
private func isMissing(_ error: any Error) -> Bool {
    let code = (error as? CocoaError)?.code
    return code == .fileReadNoSuchFile || code == .fileNoSuchFile
}

extension CrashReport {
    /// What the first line of a report says of it.
    private struct Head: Decodable {
        enum CodingKeys: String, CodingKey {
            case kind = "bug_type"
            case name
            case appName = "app_name"
            case timestamp
        }

        /// 309 for a crash.
        let kind: String
        let name: String?
        let appName: String?
        let timestamp: String?
    }

    /// Nothing for a report of something else, such as an app that hung.
    fileprivate init?(
        file: URL, origin: Origin, opening: (URL) throws -> FileHandle
    ) throws {
        let line = try firstLine(of: opening(file))
        let head = try? parsers.withLock { try $0.json.decode(Head.self, from: line) }
        guard let head, head.kind == "309" else { return nil }
        guard let date = head.timestamp.flatMap(date(ofReport:)) ?? written(file) else {
            return nil
        }
        let names = [head.name, head.appName, file.deletingPathExtension().lastPathComponent]
        self.init(
            process: names.compactMap { $0?.cleanedName }.first { !$0.isEmpty } ?? "unnamed",
            date: date, origin: origin)
    }
}

/// The bytes of a file up to the end of its first line. A line that never ends is no report.
private func firstLine(of handle: FileHandle) throws -> Data {
    defer { try? handle.close() }
    var line = Data()
    while line.count < 65_536, let piece = try handle.read(upToCount: 4_096), !piece.isEmpty {
        if let end = piece.firstIndex(of: UInt8(ascii: "\n")) { return line + piece[..<end] }
        line += piece
    }
    return line
}

/// What reads the first line of a report and the time in it. Each is made once, and one report is read with them
/// at a time (plan 12, R3-10).
private struct Parsers {
    let json = JSONDecoder()
    let time = DateFormatter()

    init() {
        time.locale = Locale(identifier: "en_US_POSIX")
        time.dateFormat = "yyyy-MM-dd HH:mm:ss.SS Z"
    }
}

private let parsers = Mutex(Parsers())

/// Reads the time that a report gives: `2026-12-26 13:30:00.00 +0100`.
private func date(ofReport text: String) -> Date? {
    parsers.withLock { $0.time.date(from: text) }
}
