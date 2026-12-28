import Foundation
import LanternKit

/// The list of services of the frame `hogs-services`, with its figures, but for its *Failed*, which names the day from
/// which Lantern counts (plan 04, D1). The names of one's own are stand-ins (D11).
extension HogsScene {
    public static var listing: ServiceListing {
        let now = PopoverScene.date((14, 32, 0))
        var listing = ServiceListing(now: now, home: Mac.pretendHome)
        listing.services =
            [failing] + others
            + (1...23).map { quiet("x.example.helper.\($0 + 10)", .otherSoftware) }
            + (1...539).map { quiet("com.apple.standin.\($0 + 1000)", .apple) }
        listing.opened = failing.id
        listing.starts = "every night at 02:00"
        return listing
    }

    private static let label = "com.acme.notebook-autocommit"
    private static let firstSeen = date(20_260_815, hour: 9)

    private static var failing: KnownService {
        let home = Mac.pretendHome
        let counts = ServiceCounts(
            runs: 134, seenRuns: 134, failedRuns: 134, firstSeen: firstSeen,
            lastRun: ServiceRun(at: PopoverScene.date((2, 0, 0)), result: .code(1)))
        return KnownService(
            id: ServiceID(label: label, domain: .user(Mac.pretendUser)), state: .failing,
            since: firstSeen, lastExit: .code(1), runs: 134, counts: counts, owner: .mine,
            program: "/bin/zsh", arguments: ["zsh", "\(home)/bin/notebook-autocommit.sh"],
            definition: "\(home)/Library/LaunchAgents/\(label).plist")
    }

    /// The five rows that the frame shows of the other software.
    private static var others: [KnownService] {
        let login = date(20_261_221, hour: 9)
        let today = PopoverScene.date((14, 5, 0))
        return [
            other("com.docker.vmnetd", .running, since: login, lastExit: .never, runs: 1),
            other("homebrew.mxcl.redis", .running, since: login, lastExit: .never, runs: 1),
            other("com.google.keystone.agent", .idle, since: today, lastExit: .code(0), runs: 212),
            other("org.openvpn.client", .idle, since: login, lastExit: .code(0), runs: 1),
            other("us.zoom.ZoomDaemon", .idle, since: login, lastExit: .code(0), runs: 2),
        ]
    }

    private static func other(
        _ label: String, _ state: ServiceState, since: Date, lastExit: LastExit, runs: Int
    ) -> KnownService {
        KnownService(
            id: ServiceID(label: label, domain: .system), state: state, since: since,
            lastExit: lastExit, runs: runs, owner: .otherSoftware)
    }

    private static func quiet(_ label: String, _ owner: ServiceOwner) -> KnownService {
        KnownService(
            id: ServiceID(label: label, domain: .system), state: .idle,
            since: date(20_261_221, hour: 9), lastExit: .code(0),
            runs: owner == .apple ? nil : 1, owner: owner)
    }

    private static func date(_ day: Int, hour: Int) -> Date {
        Day(number: day).start(in: .gmt) + Double(hour * 3_600)
    }
}
