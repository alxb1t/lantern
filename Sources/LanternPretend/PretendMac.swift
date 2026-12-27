import LanternKit

extension Mac {
    /// The user of the pretend Mac.
    public static let pretendUser: UInt32 = 501

    /// A Mac on which a test says what it needs to, and all else is quiet and in order.
    public static func pretend(
        load: Load? = .pretend, processes: [RunningProcess]? = .pretend
    ) -> Mac {
        Mac(
            user: pretendUser, load: PretendReader(load), processes: PretendReader(processes))
    }
}

extension Load {
    public static let pretend = Load(
        oneMinute: 1.5, fiveMinutes: 2, fifteenMinutes: 2.25, cores: 8)
}

extension [RunningProcess] {
    public static let pretend = [
        RunningProcess(
            id: 1, parent: 0, user: 0, residentBytes: 16_777_216, cpuTime: .seconds(720),
            path: "/sbin/launchd"),
        RunningProcess(
            id: 310, parent: 1, user: 88, residentBytes: 67_108_864, cpuTime: .seconds(3_723),
            path: "/usr/libexec/shuttled"),
        RunningProcess(
            id: 412, parent: 1, user: Mac.pretendUser, residentBytes: 268_435_456,
            cpuTime: .milliseconds(62_500),
            path: "/Applications/Loom Studio.app/Contents/MacOS/Loom Studio"),
    ]
}
