import Foundation
import Synchronization
import Testing

@testable import LanternKit

/// Noon on 27 December 2026, in Greenwich.
private let noon = Date(timeIntervalSince1970: 1_798_372_800)
private let day: TimeInterval = 86_400

/// The two folders that macOS keeps reports in, made up by a test. They are gone when it lets go of them.
private struct ReportFolders {
    private let root: TemporaryFolder
    let user: URL
    let system: URL

    init() throws {
        root = try TemporaryFolder()
        user = root.url.appending(path: "user")
        system = root.url.appending(path: "system")
        for folder in [user, system] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
    }

    /// Writes a report with this first line, changed a day before noon unless a test says when.
    func write(_ firstLine: String, to file: URL, changed: Date = noon - day) throws {
        try root.write(Data("\(firstLine)\n{\n  \"bug_type\" : \"309\"\n}\n".utf8), to: file)
        try FileManager.default.setAttributes([.modificationDate: changed], ofItemAtPath: file.path)
    }

    /// Lets nobody read this folder or this report.
    func close(_ url: URL) throws {
        try root.close(url)
    }

    func read() -> Crashes? {
        CrashReportReader(user: user, system: system, now: { noon }).read().value
    }

    /// The same, and the names of the reports that were opened for it.
    func readAndSeeWhatIsOpened() -> (crashes: Crashes?, opened: [String]) {
        let opened = Mutex<[String]>([])
        let reader = CrashReportReader(
            user: user, system: system, now: { noon },
            opening: { file in
                opened.withLock { $0.append(file.lastPathComponent) }
                return try FileHandle(forReadingFrom: file)
            })
        let crashes = reader.read().value
        return (crashes, opened.withLock(\.self).sorted())
    }
}

private func crash(of name: String, at time: String) -> String {
    #"{"app_name":"\#(name)","timestamp":"\#(time)","bug_type":"309","name":"\#(name)"}"#
}

@Test func theCrashesOfTheUserAndOfTheSystemAreReadNewestFirst() throws {
    let folders = try ReportFolders()
    try folders.write(
        crash(of: "weaver", at: "2026-12-26 13:30:00.00 +0100"),
        to: folders.user.appending(path: "weaver-2026-12-26-133000.ips"))
    try folders.write(
        crash(of: "shuttled", at: "2026-12-27 06:00:00.00 +0000"),
        to: folders.system.appending(path: "shuttled-2026-12-27-060000.ips"))

    #expect(
        folders.read()
            == Crashes(
                reports: [
                    CrashReport(process: "shuttled", date: noon - 6 * 3_600, origin: .system),
                    CrashReport(process: "weaver", date: noon - day + 1_800, origin: .user),
                ], unreadable: []))
}

@Test func aReportThatMacOSHasPutAwayIsCounted() throws {
    let folders = try ReportFolders()
    try folders.write(
        crash(of: "weaver", at: "2026-12-20 12:00:00.00 +0000"),
        to: folders.user.appending(path: "Retired/weaver-2026-12-20-120000.ips"))

    #expect(folders.read()?.reports.map(\.process) == ["weaver"])
}

@Test(arguments: [
    // An app that hung.
    #"{"app_name":"weaver","timestamp":"2026-12-26 12:00:00.00 +0000","bug_type":"298"}"#,
    #"{"app_name":"weaver","timestamp":"2026-12-26 12:00:00.00 +0000"}"#,
    "weaver has crashed",
    "",
])
func whatIsNoCrashInItsFirstLineIsLeftOut(firstLine: String) throws {
    let folders = try ReportFolders()
    try folders.write(firstLine, to: folders.user.appending(path: "weaver.ips"))

    #expect(folders.read() == Crashes(reports: [], unreadable: []))
}

@Test func aCrashIsKeptForThirtyDays() throws {
    let folders = try ReportFolders()
    try folders.write(
        crash(of: "weaver", at: "2026-11-27 12:00:00.00 +0000"),
        to: folders.user.appending(path: "a.ips"))
    try folders.write(
        crash(of: "carder", at: "2026-11-27 11:59:59.00 +0000"),
        to: folders.user.appending(path: "b.ips"))

    #expect(folders.read()?.reports.map(\.process) == ["weaver"])
}

@Test func aReportWithoutATimeHasTheDayItWasWritten() throws {
    let folders = try ReportFolders()
    try folders.write(
        #"{"app_name":"weaver","bug_type":"309"}"#, to: folders.user.appending(path: "a.ips"),
        changed: noon - 2 * day)
    try folders.write(
        #"{"app_name":"carder","timestamp":"yesterday","bug_type":"309"}"#,
        to: folders.user.appending(path: "b.ips"), changed: noon - 31 * day)

    #expect(
        folders.read()?.reports == [
            CrashReport(process: "weaver", date: noon - 2 * day, origin: .user)
        ])
}

/// macOS keeps reports for longer than that, and there may be many of them (plan 12, D9).
@Test func aReportThatWasLastChangedMoreThan30DaysAgoIsNotOpened() throws {
    let folders = try ReportFolders()
    let line = crash(of: "weaver", at: "2026-12-26 12:00:00.00 +0000")
    try folders.write(line, to: folders.user.appending(path: "new.ips"))
    try folders.write(
        line, to: folders.user.appending(path: "of-the-edge.ips"), changed: noon - 30 * day)
    try folders.write(
        line, to: folders.user.appending(path: "old.ips"), changed: noon - 30 * day - 1)
    try folders.write(
        line, to: folders.system.appending(path: "Retired/older.ips"), changed: noon - 90 * day)

    let (crashes, opened) = folders.readAndSeeWhatIsOpened()

    #expect(opened == ["new.ips", "of-the-edge.ips"])
    #expect(crashes?.reports.count == 2)
    #expect(crashes?.unreadable == [])
}

@Test func aFirstLineMayBeLong() throws {
    let folders = try ReportFolders()
    let padding = String(repeating: "x", count: 10_000)
    try folders.write(
        #"{"app_name":"weaver","more":"\#(padding)","bug_type":"309"}"#,
        to: folders.user.appending(path: "a.ips"))

    #expect(folders.read()?.reports.count == 1)
}

@Test func aFolderThatIsNotThereHasNoCrashes() throws {
    let folders = try ReportFolders()
    try FileManager.default.removeItem(at: folders.user)

    #expect(folders.read() == Crashes(reports: [], unreadable: []))
}

@Test func whatCannotBeReadIsToldFromWhatIsEmpty() throws {
    let folders = try ReportFolders()
    let retired = folders.user.appending(path: "Retired")
    let shuttled = folders.system.appending(path: "shuttled.ips")
    try folders.write(
        crash(of: "weaver", at: "2026-12-26 12:00:00.00 +0000"),
        to: folders.user.appending(path: "weaver.ips"))
    try folders.write("", to: retired.appending(path: "carder.ips"))
    try folders.write("", to: shuttled)
    try folders.close(retired)
    try folders.close(shuttled)

    let crashes = try #require(folders.read())

    #expect(crashes.reports.map(\.process) == ["weaver"])
    #expect(crashes.unreadable.count == 2)
    #expect(crashes.unreadable.contains { $0.hasSuffix("user/Retired") })
    #expect(crashes.unreadable.contains { $0.hasSuffix("system/shuttled.ips") })
}

@Test func whenNeitherFolderCanBeReadTheCrashesAreNotKnown() throws {
    let folders = try ReportFolders()
    try folders.close(folders.user)
    try folders.close(folders.system)

    #expect(folders.read() == nil)
}
