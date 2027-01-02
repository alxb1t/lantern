import Foundation
import LanternPretend
import Testing

@testable import LanternKit

private let clock = ClockStyle(has24Hours: true, timeZone: .gmt)
/// The 26th of December 2026 at 14:32.
private let now = Date(timeIntervalSince1970: 1_798_295_520)

private func id(_ label: String) -> ServiceID {
    ServiceID(label: label, domain: .user(501))
}

private func service(
    _ label: String, _ owner: ServiceOwner = .otherSoftware, _ state: ServiceState = .idle,
    since: Date = now - 60, lastExit: LastExit = .code(0), runs: Int? = 1,
    counts: ServiceCounts? = nil, program: String? = nil, arguments: [String] = [],
    definition: String? = nil
) -> KnownService {
    KnownService(
        id: id(label), state: state, since: since, lastExit: lastExit, runs: runs, counts: counts,
        owner: owner, program: program, arguments: arguments, definition: definition)
}

private func built(
    _ services: [KnownService], change: (inout ServiceListing) -> Void = { _ in }
) throws -> HogsContent.Services {
    var listing = ServiceListing(now: now, home: "/Users/loom")
    listing.services = services
    change(&listing)
    return try #require(HogsContent.Services(listing, clock: clock))
}

extension HogsContent.Services {
    /// Each item in a few words.
    fileprivate var words: [String] {
        items.map {
            switch $0 {
            case .service(let row): row.name
            case .detail: "detail"
            case .group(let group):
                "\(group.isUnfolded ? "v" : ">") \(group.title) \(group.count)"
                    + (group.note.isEmpty ? "" : ", \(group.note)")
            case .more(_, let title): title
            }
        }
    }

    fileprivate var rows: [HogsContent.ServiceRow] {
        items.compactMap { if case .service(let row) = $0 { row } else { nil } }
    }
}

@Test func nothingIsListedBeforeTheServicesAreRead() {
    let listing = ServiceListing(now: now, home: "/Users/loom")
    #expect(HogsContent.Services(listing, clock: clock) == nil)
}

/// Done when: the failing service is at the top, *Mine* says `listed above`, and *Apple* is folded with
/// `none failing`.
@Test func theFailingServiceIsAtTheTopAndItsGroupSaysThatItIsListedThere() throws {
    let list = try built([
        service("com.acme.loom", .mine, .failing, lastExit: .code(1)),
        service("com.acme.vmnetd", .otherSoftware, .running),
        service("com.apple.shuttled", .apple),
    ])

    #expect(
        list.words == [
            "com.acme.loom", "v Mine 1, listed above", "v Other software 1", "com.acme.vmnetd",
            "> Apple 1, none failing",
        ])
    #expect(list.headline == "3 services, 1 failing")
}

@Test func crashLoopingStandsBeforeFailingAndAGroupGoesByRunningAndName() throws {
    let list = try built([
        service("b.fails", .otherSoftware, .failing),
        service("d.idle"),
        service("e.runs", .otherSoftware, .running),
        service("c.idle"),
        service("z.loops", .mine, .crashLooping),
        service("a.mine", .mine),
    ])

    #expect(
        list.words == [
            "z.loops", "b.fails", "v Mine 2, 1 listed above", "a.mine",
            "v Other software 4, 1 listed above", "e.runs", "c.idle", "d.idle",
            "> Apple 0, none failing",
        ])
    #expect(list.headline == "6 services, 1 crash-looping, 1 failing")
    #expect(list.isCrashLooping)
}

@Test func aGroupWithoutServicesIsFolded() throws {
    let list = try built([service("com.acme.vmnetd")])

    #expect(list.words.first == "> Mine 0")
}

@Test func aGroupShowsItsFirstFiveAndTheRestAfterShowMore() throws {
    let services = (10..<38).map { service("com.acme.\($0)") }

    let short = try built(services)
    #expect(short.rows.count == 5)
    #expect(short.words.contains("Show 23 more"))

    let long = try built(services) { $0.long = [.otherSoftware] }
    #expect(long.rows.count == 28)
    #expect(!long.words.contains { $0.hasPrefix("Show") })
}

@Test func aGroupIsFoldedAndUnfoldedByWhatWasChosen() throws {
    let services = [service("com.acme.a"), service("com.apple.b", .apple)]

    let list = try built(services) { $0.unfolded = [.otherSoftware: false, .apple: true] }

    #expect(
        list.words == [
            "> Mine 0", "> Other software 1", "v Apple 1, none failing", "com.apple.b",
        ])
}

@Test func aRowSaysItsStateSinceWhenItsRunsAndItsLastExit() throws {
    let list = try built([
        service("a.today", since: now - 27 * 60, lastExit: .code(0), runs: 212),
        service("b.days", .otherSoftware, .running, since: now - 5 * 86_400, lastExit: .never),
        service("c.year", since: now - 400 * 86_400, lastExit: .signal(6), runs: nil),
    ])

    let rows = list.rows
    #expect(rows.map(\.name) == ["b.days", "a.today", "c.year"])
    #expect(rows.map(\.since) == ["21 Dec", "14:05", "21 Nov 2025"])
    #expect(rows.map(\.runs) == ["1", "212", "not available"])
    #expect(rows.map(\.lastExit) == ["none", "0", "signal 6"])
    #expect(rows.map(\.isLastExitSoft) == [false, true, false])
    #expect(rows.map(\.stateWords) == ["running", "idle", "idle"])
    #expect(rows[1].spoken == "a.today, idle, since 14:05, 212 runs, last exit 0")
}

/// The runs that Lantern counted stand in the row, not those of macOS since the login.
@Test func theRunsOfARowAreThoseThatWereCounted() throws {
    let counts = ServiceCounts(
        runs: 134, seenRuns: 3, failedRuns: 3, firstSeen: now, lastRun: nil)

    let list = try built([service("a", runs: 2, counts: counts)])

    #expect(list.rows.map(\.runs) == ["134"])
}

/// Those of Apple's are not counted: they stand in the row once they were asked for.
@Test func theRunsOfApplesAreEmptyUntilTheyWereAskedFor() throws {
    let services = ["a", "b", "c"].map { service($0, .apple, runs: nil) }

    let list = try built(services) {
        $0.unfolded = [.apple: true]
        $0.runsOfApples = [id("a"): 7, id("b"): nil]
    }

    #expect(list.rows.map(\.runs) == ["7", "not available", ""])
}

/// Done when: `3 of 3 runs since` its first day.
@Test func theDetailSaysWhatItRunsWhereItIsDefinedAndHowItEnded() throws {
    let counts = ServiceCounts(
        runs: 3, seenRuns: 3, failedRuns: 3, firstSeen: now + 86_400,
        lastRun: ServiceRun(at: now - 12 * 3_600 - 32 * 60, result: .code(1)))
    let loom = service(
        "com.acme.loom", .mine, .failing, lastExit: .code(1), counts: counts, program: "/bin/zsh",
        arguments: ["zsh", "/Users/loom/bin/loom.sh"],
        definition: "/Users/loom/Library/LaunchAgents/com.acme.loom.plist")

    let list = try built([loom]) {
        $0.opened = id("com.acme.loom")
        $0.starts = "every night at 02:00"
    }

    #expect(list.words.prefix(2) == ["com.acme.loom", "detail"])
    #expect(list.rows.first?.isOpened == true)
    let detail = try #require(list.opened)
    #expect(detail.command == "/bin/zsh ~/bin/loom.sh")
    #expect(detail.definedIn == "~/Library/LaunchAgents/com.acme.loom.plist")
    #expect(detail.path == "/Users/loom/Library/LaunchAgents/com.acme.loom.plist")
    #expect(detail.starts == "every night at 02:00")
    #expect(detail.lastRun == "today 02:00, ended with exit code 1")
    #expect(detail.failed == "3 of 3 runs since 27 Dec")
    #expect(!detail.isCopied)
    #expect(
        list.stops == [
            .service(loom.id), .finder(loom.id), .copy(loom.id), .group(.mine),
            .group(.otherSoftware), .group(.apple),
        ])
}

@Test(arguments: [
    (
        ServiceRun(at: now - 5 * 86_400 - 12 * 3_600 - 32 * 60, result: .signal(6)),
        "21 Dec 02:00, ended by signal 6"
    ),
    (ServiceRun(at: now - 27 * 60, result: nil), "today 14:05, still running"),
    (nil, "not seen yet; macOS says: ended with exit code 0"),
])
func theLastRunIsSaidByItsDayAndHowItEnded(run: ServiceRun?, words: String) throws {
    let counts = ServiceCounts(
        runs: 1, seenRuns: 1, failedRuns: 0, firstSeen: now, lastRun: run)

    let list = try built([service("a", counts: counts)]) { $0.opened = id("a") }

    #expect(list.opened?.lastRun == words)
    #expect(list.opened?.failed == "0 of 1 run since 26 Dec")
}

/// macOS says how the last run ended also where Lantern did not see it, and the detail says no less than the row.
/// Of Apple's an exit code of 0 stands also where no run has ended, and says nothing.
@Test(
    arguments: [
        (ServiceOwner.apple, LastExit.code(1), "not seen yet; macOS says: ended with exit code 1"),
        (.apple, .signal(6), "not seen yet; macOS says: ended by signal 6"),
        (.apple, .code(0), "not seen yet"),
        (.otherSoftware, .code(78), "not seen yet; macOS says: ended with exit code 78"),
        (.otherSoftware, .code(0), "not seen yet; macOS says: ended with exit code 0"),
        (.otherSoftware, .never, "not seen yet"),
    ] as [(ServiceOwner, LastExit, String)])
func aLastRunThatWasNotSeenIsSaidAsMacOSSaysItEnded(
    owner: ServiceOwner, lastExit: LastExit, words: String
) throws {
    let list = try built([service("a", owner, lastExit: lastExit)]) {
        $0.unfolded = [.apple: true]
        $0.opened = id("a")
    }

    #expect(list.opened?.lastRun == words)
}

@Test func whatIsNotKnownOfAServiceIsSaidSo() throws {
    let counts = ServiceCounts(runs: 4, seenRuns: 0, failedRuns: 0, firstSeen: now, lastRun: nil)

    let mine = try built([service("a", counts: counts)]) { $0.opened = id("a") }
    let apples = try built([service("b", .apple, runs: nil)]) {
        $0.unfolded = [.apple: true]
        $0.opened = id("b")
    }

    #expect(mine.opened?.command == "not available")
    #expect(mine.opened?.definedIn == "not available")
    #expect(mine.opened?.path == nil)
    #expect(mine.opened?.failed == "not seen yet")
    #expect(apples.opened?.failed == "not counted for Apple's services")
    #expect(apples.opened?.lastRun == "not seen yet")
    // Without a file the two buttons are not stops of the keyboard.
    #expect(!mine.stops.contains(.copy(id("a"))))
}

@Test func theKeyboardGoesFromStopToStopAndStaysAtTheEnds() {
    let stops: [ServiceStop] = [.group(.mine), .group(.otherSoftware), .group(.apple)]

    #expect(stops.stop(after: nil, by: 1) == .group(.mine))
    #expect(stops.stop(after: .group(.mine), by: 1) == .group(.otherSoftware))
    #expect(stops.stop(after: .group(.mine), by: -1) == .group(.mine))
    #expect(stops.stop(after: .group(.apple), by: 1) == .group(.apple))
}

/// `Show … more` is gone once it was pressed: the keyboard is then at what stands in its place.
@Test func aStopThatIsGoneLeavesTheKeyboardAtItsPlace() {
    let a = id("a")
    let b = id("b")
    let before: [ServiceStop] = [.service(a), .more(.mine), .group(.apple)]
    let after: [ServiceStop] = [.service(a), .service(b), .group(.apple)]

    #expect(after.kept(.more(.mine), from: before) == .service(b))
    #expect(after.kept(.group(.apple), from: before) == .group(.apple))
    #expect(after.kept(nil, from: before) == nil)
    #expect([ServiceStop]().kept(.service(a), from: before) == nil)
}

/// The picture `hogs-services` has the figures of its frame.
@Test func theSceneOfTheServicesSaysWhatItsFrameSays() throws {
    let content = HogsScene.services.content
    let list = try #require(content.services)

    #expect(list.headline == "568 services, 1 failing")
    #expect(
        list.words == [
            "com.acme.notebook-autocommit", "detail", "v Mine 1, listed above",
            "v Other software 28", "com.docker.vmnetd", "homebrew.mxcl.redis",
            "com.google.keystone.agent", "org.openvpn.client", "us.zoom.ZoomDaemon", "Show 23 more",
            "> Apple 539, none failing",
        ])
    #expect(list.rows.map(\.since) == ["15 Aug", "21 Dec", "21 Dec", "14:05", "21 Dec", "21 Dec"])
    #expect(list.rows.map(\.runs) == ["134", "1", "1", "212", "1", "2"])
    #expect(list.rows.map(\.lastExit) == ["1", "none", "none", "0", "0", "0"])
    #expect(list.opened?.command == "/bin/zsh ~/bin/notebook-autocommit.sh")
    #expect(list.opened?.lastRun == "today 02:00, ended with exit code 1")
    #expect(list.opened?.failed == "134 of 134 runs since 15 Aug")
}

@Test func theTooltipsOfAServiceHaveItsWholeLabelItsCommandAndItsFile() throws {
    let label = "com.acme.loom.shuttle.that-runs-every-night-of-the-week"
    let loom = service(
        label, .mine, program: "/bin/zsh",
        arguments: ["zsh", "/Users/loom/bin/loom.sh", "--all"],
        definition: "/Users/loom/Library/LaunchAgents/\(label).plist")

    let list = try built([loom]) { $0.opened = id(label) }

    #expect(list.rows.map(\.tooltip) == [label])
    #expect(list.opened?.commandTooltip == "/bin/zsh ~/bin/loom.sh --all")
    #expect(list.opened?.definedInTooltip == "~/Library/LaunchAgents/\(label).plist")
}

/// A command and a label are words from outside (plan 11, D6): a tooltip has none of what turns their direction or
/// ends a line in the middle.
@Test func aTooltipTakesNoWordsFromOutsideAsTheyAre() throws {
    let loom = service(
        "com.acme.\u{202E}loom", .mine, program: "/bin/sh",
        arguments: ["sh", "-c", "echo weft\necho \u{202E}warp\u{7}"],
        definition: "/Users/loom/Library/\u{2066}loom.plist")

    let list = try built([loom]) { $0.opened = loom.id }

    #expect(list.rows.map(\.tooltip) == ["com.acme.loom"])
    #expect(list.opened?.commandTooltip == "/bin/sh -c echo weft echo warp")
    #expect(list.opened?.definedInTooltip == "~/Library/loom.plist")
}
