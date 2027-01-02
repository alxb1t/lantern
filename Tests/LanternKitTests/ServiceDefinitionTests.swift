import Foundation
import Testing

@testable import LanternKit

/// What the reader makes of a definition file with these keys.
private func definition(_ keys: String) throws -> ServiceDefinition? {
    let folder = try TemporaryFolder()
    let file = folder.url.appending(path: "com.acme.loom.plist")
    let text = """
        <?xml version="1.0" encoding="UTF-8"?>
        <plist version="1.0"><dict>
        <key>Label</key><string>com.acme.loom</string>
        \(keys)
        </dict></plist>
        """
    try folder.write(Data(text.utf8), to: file)
    return PlistDefinitionReader().read(file.path).value
}

private func starts(
    _ keys: String, has24Hours: Bool = true, in domain: ServiceDomain = .user(501)
) throws -> String {
    let clock = ClockStyle(has24Hours: has24Hours, timeZone: .gmt)
    return try #require(try definition(keys)).startsInWords(clock, domain)
}

private func calendar(_ entries: String...) -> String {
    let dictionaries = entries.map { entry in
        let pairs = entry.split(separator: " ").map { pair in
            let parts = pair.split(separator: "=")
            return "<key>\(parts[0])</key><integer>\(parts[1])</integer>"
        }
        return "<dict>\(pairs.joined())</dict>"
    }
    let value = entries.count == 1 ? dictionaries[0] : "<array>\(dictionaries.joined())</array>"
    return "<key>StartCalendarInterval</key>\(value)"
}

private func interval(_ seconds: Int) -> String {
    "<key>StartInterval</key><integer>\(seconds)</integer>"
}

private let atLoad = "<key>RunAtLoad</key><true/>"
private let keptAlive = "<key>KeepAlive</key><true/>"
private func keepAlive(_ rules: String) -> String {
    "<key>KeepAlive</key><dict>\(rules)</dict>"
}

/// A rule of `KeepAlive` that names things, each with whether it is to be there.
private func state(_ key: String, _ name: String, _ isThere: Bool) -> String {
    "<key>\(key)</key><dict><key>\(name)</key><\(isThere)/></dict>"
}

private func events(_ streams: String...) -> String {
    let streams = streams.map { "<key>\($0)</key><dict/>" }
    return "<key>LaunchEvents</key><dict>\(streams.joined())</dict>"
}

private let watches = "<key>WatchPaths</key><array><string>/tmp/loom</string></array>"

/// The keys of a definition, and what is said of when it starts.
private let cases: [(String, String)] = [
    (calendar("Hour=2 Minute=0"), "every night at 02:00"),
    (calendar("Hour=0 Minute=5"), "every night at 00:05"),
    (calendar("Hour=5 Minute=59"), "every night at 05:59"),
    (calendar("Hour=6 Minute=0"), "every day at 06:00"),
    (calendar("Hour=14 Minute=30"), "every day at 14:30"),
    (calendar("Hour=20 Minute=0", "Hour=8 Minute=0"), "every day at 08:00 and 20:00"),
    (
        calendar("Hour=8 Minute=0", "Hour=12 Minute=0", "Hour=18 Minute=0"),
        "every day at 08:00, 12:00, and 18:00"
    ),
    (calendar("Hour=1 Minute=0", "Hour=3 Minute=0"), "every night at 01:00 and 03:00"),
    (calendar("Minute=0"), "every hour"),
    (calendar("Minute=15"), "every hour at minute 15"),
    (calendar("Minute=30", "Minute=0"), "every hour at minutes 0 and 30"),
    (calendar("Weekday=1 Hour=2 Minute=0"), "every Monday at 02:00"),
    (calendar("Weekday=0 Hour=9 Minute=0"), "every Sunday at 09:00"),
    (
        calendar("Weekday=5 Hour=9 Minute=0", "Weekday=1 Hour=9 Minute=0"),
        "every Monday and Friday at 09:00"
    ),
    (
        calendar("Weekday=7 Hour=9 Minute=0", "Weekday=6 Hour=9 Minute=0"),
        "every Saturday and Sunday at 09:00"
    ),
    (calendar("Day=1 Hour=2 Minute=0"), "on the 1st of each month at 02:00"),
    (
        calendar("Day=2 Hour=2 Minute=0", "Day=23 Hour=2 Minute=0"),
        "on the 2nd and 23rd of each month at 02:00"
    ),
    (calendar("Day=11 Hour=2 Minute=0"), "on the 11th of each month at 02:00"),
    (interval(1), "every second"),
    (interval(30), "every 30 seconds"),
    (interval(60), "every minute"),
    (interval(300), "every 5 minutes"),
    (interval(3_600), "every hour"),
    (interval(5_400), "every 90 minutes"),
    (interval(7_200), "every 2 hours"),
    (interval(86_400), "every day"),
    (interval(259_200), "every 3 days"),
    (atLoad, "at login"),
    (watches, "when a file changes"),
    (
        "<key>QueueDirectories</key><array><string>/tmp/loom</string></array>",
        "when a file changes"
    ),
    (keptAlive, "kept running"),
    (keepAlive("<key>SuccessfulExit</key><false/>"), "restarted if it exits with an error"),
    (keepAlive("<key>SuccessfulExit</key><true/>"), "restarted if it exits without an error"),
    (keepAlive("<key>Crashed</key><true/>"), "restarted if it crashes"),
    (keepAlive("<key>Crashed</key><false/>"), "restarted unless it crashes"),
    (
        keepAlive("<key>SuccessfulExit</key><false/><key>Crashed</key><true/>"),
        "restarted if it crashes or exits with an error"
    ),
    // It counts from the first start on demand: the rule is the same.
    (
        keepAlive("<key>AfterInitialDemand</key><true/><key>SuccessfulExit</key><false/>"),
        "restarted if it exits with an error"
    ),
    (keepAlive(state("PathState", "/tmp/loom", true)), "kept running while a file is there"),
    (keepAlive(state("PathState", "/tmp/loom", false)), "kept running while a file is not there"),
    (
        keepAlive(state("OtherJobEnabled", "com.acme.shuttle", true)),
        "kept running while another service is on"
    ),
    (
        keepAlive(state("OtherJobEnabled", "com.acme.shuttle", false)),
        "kept running while another service is off"
    ),
    (keepAlive("<key>NetworkState</key><true/>"), "kept running while the network is up"),
    (keepAlive("<key>NetworkState</key><false/>"), "kept running while the network is down"),
    (
        keepAlive("<key>Crashed</key><true/>" + state("PathState", "/tmp/loom", true)),
        "restarted if it crashes, and kept running while a file is there"
    ),
    (
        atLoad + events("com.apple.iokit.matching") + keepAlive("<key>Crashed</key><true/>"),
        "at login, when matching hardware appears, and restarted if it crashes"
    ),
    (events("com.apple.iokit.matching"), "when matching hardware appears"),
    (events("com.apple.notifyd.matching"), "on a notification of the system"),
    (
        events("com.apple.distnoted.matching", "com.apple.notifyd.matching"),
        "on a notification of the system"
    ),
    (events("com.apple.xpc.activity"), "when macOS schedules it"),
    (events("com.apple.bg.system.task"), "when macOS schedules it"),
    (events("com.apple.fsevents.matching") + watches, "when a file changes"),
    (events("com.acme.loom.events"), "on an event of the system"),
    (
        events("com.apple.xpc.activity", "com.acme.loom.events", "com.apple.iokit.matching"),
        "when matching hardware appears, when macOS schedules it, and on an event of the system"
    ),
    ("<key>StartOnMount</key><true/>", "when a disk is mounted"),
    (atLoad + "<key>StartOnMount</key><true/>", "at login, and when a disk is mounted"),
    ("<key>KeepAlive</key><false/>", "on demand"),
    ("<key>Sockets</key><dict/>", "on demand"),
    ("<key>MachServices</key><dict><key>com.acme.loom</key><true/></dict>", "on demand"),
    ("", "on demand"),
    ("<key>RunAtLoad</key><false/>", "on demand"),
    (atLoad + keptAlive, "at login, and kept running"),
    (
        calendar("Hour=2 Minute=0") + atLoad + watches,
        "every night at 02:00, at login, and when a file changes"
    ),
    (interval(600) + atLoad, "every 10 minutes, and at login"),
    (atLoad + "<key>MachServices</key><dict/>", "at login"),
    // None of the cases.
    (calendar("Month=1 Day=1 Hour=2 Minute=0"), "as its definition says"),
    (calendar("Hour=2"), "as its definition says"),
    (calendar("Weekday=1 Day=1 Hour=2 Minute=0"), "as its definition says"),
    (calendar("Weekday=1 Hour=2 Minute=0", "Weekday=2 Hour=3 Minute=0"), "as its definition says"),
    (calendar("Hour=2 Minute=0", "Minute=5"), "as its definition says"),
    (calendar("Hour=24 Minute=0"), "as its definition says"),
    (calendar("Weekday=1 Hour=2 Minute=0") + interval(0), "as its definition says"),
    ("<key>StartCalendarInterval</key><dict/>", "as its definition says"),
    ("<key>LaunchEvents</key><dict/>", "as its definition says"),
    ("<key>LaunchEvents</key><true/>", "as its definition says"),
    // A rule of `KeepAlive` that there are no words for, whatever else starts it.
    (keepAlive(""), "as its definition says"),
    (keepAlive("<key>AfterInitialDemand</key><true/>"), "as its definition says"),
    (atLoad + keepAlive("<key>Woven</key><true/>"), "as its definition says"),
    (keepAlive("<key>Crashed</key><string>yes</string>"), "as its definition says"),
    (
        keepAlive(
            "<key>PathState</key><dict><key>/tmp/a</key><true/><key>/tmp/b</key><false/></dict>"),
        "as its definition says"
    ),
    (keepAlive("<key>PathState</key><dict/>"), "as its definition says"),
]

@Test(arguments: cases)
func whenAServiceStartsIsSaidInWords(keys: String, words: String) throws {
    #expect(try starts(keys) == words)
}

@Test func theTimeIsWrittenAsTheClockSays() throws {
    #expect(
        try starts(calendar("Hour=2 Minute=0"), has24Hours: false) == "every night at 2:00 AM")
    #expect(
        try starts(calendar("Hour=14 Minute=5"), has24Hours: false) == "every day at 2:05 PM")
}

@Test func aServiceOfTheSystemStartsWithTheMac() throws {
    #expect(try starts(atLoad, in: .system) == "when the Mac starts")
}

@Test func aFileThatCannotBeReadOrIsNoDefinitionGivesNothing() throws {
    let folder = try TemporaryFolder()
    let file = folder.url.appending(path: "loom.plist")
    #expect(PlistDefinitionReader().read(file.path).value == nil)
    try folder.write(Data("a letter".utf8), to: file)
    #expect(PlistDefinitionReader().read(file.path).value == nil)
}
