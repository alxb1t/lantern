import Foundation
import LanternPretend
import Synchronization
import Testing

@testable import LanternKit

// A program, a service and a crash report name themselves. A name from outside holds no control character and none
// that turns the direction of the text, and where Lantern speaks in its own name it is cut short (plan 11, D6).

/// An escape sequence, a tab, a direction override and a mark that turns the direction, around the letters of `loom`.
private let dirty = "\u{1B}lo\tom\u{202E}\u{200F}\u{2066}\u{61C}\u{85}"
private let long = String(repeating: "loom", count: 50)
private let short = String(long.prefix(39)) + "…"

@Test func theNameOfAProcessIsReadWithoutThem() {
    let path = "/opt/acme/bin/\(dirty)"
    let processes = PsProcessReader(
        tools: PretendToolRunner([.ps: .output("9 1 501 64 0:01.00 \(path)\n")])
    ).read().value

    #expect(processes?.map(\.name) == ["loom"])
    // What shows a file in Finder goes by the path as it is.
    #expect(processes?.map(\.path) == [path])
}

@Test func theNameOfAnAppIsReadWithoutThem() {
    let processes = [
        PretendProgram(id: 9, path: "/Applications/\(dirty).app/Contents/MacOS/loom", cores: 0)
    ].running(at: .zero)

    #expect(processes.map { AppFinder(processes).app(of: $0) } == ["loom"])
}

@Test func aNameOfNothingButThemIsSaidToBeNone() {
    let processes = [PretendProgram(id: 9, path: "/opt/acme/bin/\u{202E}\u{1}", cores: 0)]
        .running(at: .zero)

    #expect(processes.map(\.name) == ["unnamed"])
}

/// A report names its program, its app or neither: then its file does.
@Test func theNameInACrashReportIsReadWithoutThem() throws {
    let folder = try TemporaryFolder()
    let report = #""timestamp":"2026-12-26 12:00:00.00 +0000","bug_type":"309""#
    let written = #"\u001blo\tom\u202e\u200f"#
    for (name, line) in [
        ("a", #"{"name":"\#(written)",\#(report)}"#),
        ("b", #"{"name":"\u202e","app_name":"warp\u2067",\#(report)}"#),
    ] {
        try folder.write(
            Data("\(line)\n".utf8), to: folder.url.appending(path: "user/\(name).ips"))
    }

    let crashes = CrashReportReader(
        user: folder.url.appending(path: "user"), system: folder.url.appending(path: "system"),
        now: { Date(timeIntervalSince1970: 1_798_372_800) }
    ).read().value

    #expect(crashes?.reports.map(\.process).sorted() == ["loom", "warp"])
}

/// The notification is Lantern's: a program says no more in it than a name. The record keeps the name whole.
@Test func aLongNameIsCutInTheNotificationOfAnOverload() async throws {
    let time = PretendTime()
    let program = PretendProgram(id: 20, path: "/opt/acme/bin/\(long)", cores: 1.12)
    let trial = try await NoticeTrial(busy: [600..<1_560], time: time) { mac in
        mac.processes = PretendReader { [program].running(at: time.now.elapsed) }
    }

    await trial.run(until: 900)

    #expect(
        await trial.sent.map(\.text) == ["Load 189 on 10 cores. Heaviest: \(short), 112% CPU."])
    #expect(try await trial.trial.processes().map(\.name) == [long])
}

@Test(arguments: [
    (long, short), (String(long.prefix(40)), String(long.prefix(40))),
    (String(long.prefix(41)), short), ("\(dirty)\n", "loom"),
])
func aLongNameIsCutInTheLineOfHealth(name: String, shown: String) throws {
    let day = Day(number: 20_261_223)
    let report = CrashReport(process: name, date: day.start(in: .gmt) + 60, origin: .user)
    let health = Health(
        crashes: Dated(CrashCount(count: 1, newest: report), date: day.start(in: .gmt)))
    let history = HealthHistory(health: health, isAsked: true, began: day)
    let clock = ClockStyle(has24Hours: true, timeZone: .gmt)

    let content = HealthContent(history, now: day.start(in: .gmt) + 3_600, clock: clock)

    let row = try #require(content.rows.first { $0.value == .crashes })
    #expect(row.line == "Newest: \(shown), 23 Dec.")
}

/// A letter with all its marks is one character, however many they are: 40 of them say as much as a program likes.
@Test func aLetterWithMarksWithoutEndIsCutToo() {
    let marked = "a" + String(repeating: "\u{301}", count: 30_000)
    let shuttle = "shuttle \(marked)"

    for name in [marked, shuttle, String(repeating: marked, count: 3)] {
        #expect(name.shortName.unicodeScalars.count <= 161)
        #expect(name.shortName.hasSuffix("…"))
    }
    #expect(shuttle.shortName.hasPrefix("shuttle "))
    // A name of a few marks, as a language writes them, is left whole.
    let few = String(repeating: "a\u{301}\u{323}", count: 40)
    #expect(few.shortName == few)
}

/// A view cuts a line itself: the list of the Hogs has the name whole.
@Test func aNameOf200CharactersIsWholeInTheListOfTheHogs() throws {
    let name = String(repeating: "loom", count: 50)
    let hog = HogsDay.Hog(
        name: name, app: name, cpuTime: .seconds(60), residentBytes: 1_024, byStretch: [])
    let day = HogsDay(
        period: .day, end: noticeMorning(), historyBegan: noticeMorning(-3_600), hasRows: nil,
        processes: [hog])

    let content = HogsContent(
        list: .processes, period: .day, day: day, isLit: true,
        clock: ClockStyle(has24Hours: true, timeZone: .gmt))

    let row = try #require(content.processes?.rows.first)
    #expect(row.name == name)
    #expect(row.app == name)
}

/// A label is shown without them, and `launchctl` is asked for the service by its label as it is.
@Test func aLabelIsShownCleanedAndAskedForAsItIs() async throws {
    let label = "com.acme.\u{202E}loom\u{1B}"
    let asked = Mutex<Set<String>>([])
    var mac = Mac.pretend(
        userServices: [
            Service(
                label: label, domain: .user(Mac.pretendUser), processID: nil, lastExit: .code(1),
                program: "/opt/acme/bin/loom", arguments: ["loom"], startsOnDemand: nil)
        ], systemServices: [])
    mac.serviceDetail = PretendServiceDetailReader { label, _ in
        _ = asked.withLock { $0.insert(label) }
        return ServiceDetail(
            definition: nil, state: "not running", program: nil, runs: 1, lastExit: .code(1))
    }
    let clock = ClockStyle(has24Hours: true, timeZone: .gmt)

    // The list is what has each service printed.
    _ = ServiceListReader(mac).read()
    var listing = ServiceListing(now: Date(), home: Mac.pretendHome)
    listing.services = [
        KnownService(
            id: ServiceID(label: label, domain: .system), state: .failing, since: Date(),
            lastExit: .code(1), owner: .otherSoftware)
    ]
    let items = try #require(HogsContent.Services(listing, clock: clock)).items

    #expect(asked.withLock(\.self) == [label])
    let names = items.compactMap { if case .service(let row) = $0 { row.name } else { nil } }
    #expect(names == ["com.acme.loom"])
    #expect(mac.report(folder: "/nowhere", user: Mac.pretendUser).contains("  com.acme.loom\n"))
}
