import Foundation
import LanternPretend
import Synchronization
import Testing

@testable import LanternKit

private let home = Mac.pretendHome
private let agents = "\(home)/Library/LaunchAgents"

/// The programs whose signature was asked for.
private final class Asked: Sendable {
    private let paths = Mutex<[String]>([])
    var all: [String] { paths.withLock(\.self) }
    func add(_ path: String) { paths.withLock { $0.append(path) } }
}

/// Who installed one service, of which launchd says this, and which signatures were asked for to tell. The programs of
/// `signed` name a team.
private func owner(
    of arguments: [String], label: String = "com.acme.loom", definedIn folder: String? = agents,
    signed: Set<String> = [], minutes: Int = 1, home: String = home, asked: Asked = Asked()
) async throws -> ServiceOwner {
    let trial = try await EngineTrial(changing: { mac in
        mac.home = home
        mac.userServices = PretendReader([
            Service(
                label: label, domain: .user(501), processID: nil, lastExit: .code(0),
                program: arguments.first, arguments: arguments, startsOnDemand: nil)
        ])
        mac.systemServices = PretendReader([])
        mac.serviceDetail = PretendServiceDetailReader { label, _ in
            ServiceDetail(
                definition: folder.map { "\($0)/\(label).plist" }, state: "not running",
                program: arguments.first, runs: 1, lastExit: .code(0))
        }
        mac.signature = PretendSignatureReader { path in
            asked.add(path)
            return signed.contains(path) ? "ACME123456" : nil
        }
    })
    await trial.run(for: .seconds(Double(minutes * 60 - 30)))
    return try #require(await trial.engine.services?.first).owner
}

@Test(arguments: [
    // A program of one's own that no developer has signed.
    ["\(home)/bin/loom", "--warp"],
    // A script: it is the script that counts, not the shell that runs it.
    ["/bin/sh", "\(home)/code/loom/commit.sh"],
    ["/bin/bash", "-l", "-o", "pipefail", "\(home)/loom.sh", "/tmp/log"],
    ["/opt/homebrew/bin/python3.12", "-u", "\(home)/loom/run.py"],
    ["/usr/local/bin/node", "~/loom/index.js"],
    ["/usr/bin/env", "ruby", "\(home)/loom.rb"],
    ["/usr/bin/env", "PATH=/usr/bin", "bash", "-c", "cd ~/loom && make"],
    ["/usr/bin/env", "\(home)/bin/loom"],
    // A command that names a path in the home folder.
    ["/bin/zsh", "-c", "exec $HOME/bin/loom --warp"],
    ["/bin/sh", "-lc", "\(home)/loom/commit.sh >> /tmp/log"],
    ["/usr/bin/osascript", "-e", "do shell script \"${HOME}/loom.sh\""],
    // A script that is run by itself.
    ["\(home)/loom/commit.sh"],
])
func whatRunsFromOnesOwnHomeIsMine(arguments: [String]) async throws {
    #expect(try await owner(of: arguments) == .mine)
}

@Test(arguments: [
    // Homebrew's.
    ["/opt/homebrew/opt/shuttle/bin/shuttled", "--foreground"],
    ["/bin/sh", "/opt/acme/loom.sh", "\(home)/data"],
    ["/bin/sh", "-c", "/usr/local/bin/loom --from /Users/loomer/bin"],
    ["/usr/bin/python3", "-m", "http.server"],
    ["/usr/bin/env", "node"],
    [],
])
func whatRunsFromElsewhereIsOtherSoftware(arguments: [String]) async throws {
    #expect(try await owner(of: arguments) == .otherSoftware)
}

@Test func aProgramThatADeveloperSignedIsOtherSoftware() async throws {
    let program = "\(home)/Applications/Loom.app/Contents/MacOS/Loom"

    #expect(try await owner(of: [program], signed: [program]) == .otherSoftware)
}

/// The signature of a program is read once.
@Test func theSignatureIsReadOnce() async throws {
    let asked = Asked()

    #expect(try await owner(of: ["\(home)/bin/loom"], minutes: 30, asked: asked) == .mine)
    #expect(asked.all == ["\(home)/bin/loom"])
}

/// Only for a file that lies in one's own agents, and a program in one's own home. A script is not opened.
@Test(arguments: [
    (["\(home)/bin/loom"], "/Library/LaunchAgents", ServiceOwner.otherSoftware),
    (["\(home)/bin/loom"], "/Library/LaunchDaemons", .otherSoftware),
    (["/opt/acme/bin/loom"], agents, .otherSoftware),
    (["/bin/sh", "\(home)/loom.sh"], agents, .mine),
    (["\(home)/loom.py"], agents, .mine),
    // macOS would ask before a file in these folders is opened: such a program counts as not signed.
    (["\(home)/Documents/loom"], agents, .mine),
    (["\(home)/Desktop/loom"], agents, .mine),
    (["\(home)/Downloads/loom"], agents, .mine),
    (["\(home)/Library/Mobile Documents/loom"], agents, .mine),
    (["\(home)/bin/../documents/loom"], agents, .mine),
])
func noSignatureIsReadThatIsNotNeeded(
    arguments: [String], folder: String, expected: ServiceOwner
) async throws {
    let asked = Asked()

    #expect(try await owner(of: arguments, definedIn: folder, asked: asked) == expected)
    #expect(asked.all == [])
}

/// A link into a guarded folder leads there all the same.
@Test func aLinkIntoAGuardedFolderIsNotFollowed() async throws {
    let folder = try TemporaryFolder()
    let home = folder.url.resolvingSymlinksInPath().path
    let program = folder.url.appending(path: "Documents/loom")
    try folder.write(Data(), to: program)
    try FileManager.default.createSymbolicLink(
        atPath: "\(home)/loom", withDestinationPath: program.path)
    let asked = Asked()

    let owner = try await owner(
        of: ["\(home)/loom"], definedIn: "\(home)/Library/LaunchAgents", home: home, asked: asked)

    #expect(owner == .mine)
    #expect(asked.all == [])
}

@Test func aServiceOfApplesIsApples() async throws {
    let asked = Asked()
    let arguments = ["\(home)/bin/loom"]

    #expect(
        try await owner(of: arguments, label: "com.apple.shuttled", asked: asked) == .apple)
    #expect(
        try await owner(of: arguments, definedIn: "/System/Library/LaunchAgents", asked: asked)
            == .apple)
    #expect(asked.all == [])
}
