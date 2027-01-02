import Foundation

/// When a service starts, by the file that defines it.
public struct ServiceDefinition: Equatable, Sendable {
    /// One time of `StartCalendarInterval`. What it does not name is any.
    public struct Time: Hashable, Sendable {
        public var minute, hour, day, weekday, month: Int?

        public init(
            minute: Int? = nil, hour: Int? = nil, day: Int? = nil, weekday: Int? = nil,
            month: Int? = nil
        ) {
            self.minute = minute
            self.hour = hour
            self.day = day
            self.weekday = weekday
            self.month = month
        }
    }

    /// One rule of `KeepAlive`: when launchd starts the service again, or keeps it running.
    public enum KeepAlive: Hashable, Sendable {
        case always
        /// After a crash, or after an end that is none.
        case crash(Bool)
        /// After an exit without an error, or after one with an error.
        case exit(isSuccessful: Bool)
        /// While the files that it names are there, or while they are not.
        case files(areThere: Bool)
        /// While the services that it names are on, or while they are off.
        case otherServices(areOn: Bool)
        case network(isUp: Bool)
        /// A rule that there are no words for.
        case other
    }

    /// What an event of `LaunchEvents` is, by the stream that it comes from. They are in the order of their words.
    public enum Event: Int, Hashable, Sendable {
        case hardware
        case notification
        /// macOS chooses the time, as for a task in the background.
        case schedule
        case other
    }

    public var times: [Time]
    /// In seconds.
    public var interval: Int?
    public var runsAtLoad: Bool
    public var watchesFiles: Bool
    public var events: Set<Event>
    public var startsOnMount: Bool
    /// The rules of `KeepAlive`: any of them holds the service.
    public var keepAlive: Set<KeepAlive>
    /// It starts for a reason that there are no words for.
    public var hasOtherStart: Bool

    public init(
        times: [Time] = [], interval: Int? = nil, runsAtLoad: Bool = false,
        watchesFiles: Bool = false, events: Set<Event> = [], startsOnMount: Bool = false,
        keepAlive: Set<KeepAlive> = [], hasOtherStart: Bool = false
    ) {
        self.times = times
        self.interval = interval
        self.runsAtLoad = runsAtLoad
        self.watchesFiles = watchesFiles
        self.events = events
        self.startsOnMount = startsOnMount
        self.keepAlive = keepAlive
        self.hasOtherStart = hasOtherStart
    }

    /// The keys of a definition file, as `man launchd.plist` names them.
    init(keys: [String: Any]) {
        let calendar = keys["StartCalendarInterval"]
        let entries = (calendar as? [String: Any]).map { [$0] } ?? calendar as? [[String: Any]]
        var times = (entries ?? []).map(Self.time)
        // One that cannot be read is a time of no fixed case.
        if calendar != nil, times.isEmpty || times.contains(nil) { times = [Time()] }
        let paths = ["WatchPaths", "QueueDirectories"]
        let streams = (keys["LaunchEvents"] as? [String: Any]).map { Set($0.keys) }
        self.init(
            times: times.compactMap(\.self), interval: keys["StartInterval"] as? Int,
            runsAtLoad: keys["RunAtLoad"] as? Bool ?? false,
            watchesFiles: paths.contains { (keys[$0] as? [Any])?.isEmpty == false }
                || streams?.contains(Self.fileStream) == true,
            events: Set((streams ?? []).compactMap(Self.event)),
            startsOnMount: keys["StartOnMount"] as? Bool == true,
            keepAlive: Self.keepAlive(keys["KeepAlive"]),
            // Events that name no stream, or are none.
            hasOtherStart: keys["LaunchEvents"] != nil && streams?.isEmpty != false)
    }

    /// The stream of the changes of files: it is said as the paths that a service watches are.
    private static let fileStream = "com.apple.fsevents.matching"

    private static func event(of stream: String) -> Event? {
        switch stream {
        case fileStream: nil
        case "com.apple.iokit.matching": .hardware
        case "com.apple.notifyd.matching", "com.apple.distnoted.matching",
            "com.apple.distnoted.matching.trusted":
            .notification
        case "com.apple.xpc.activity", "com.apple.bg.system.task": .schedule
        default: .other
        }
    }

    /// `KeepAlive` is yes or no, or a dictionary of rules, as `man launchd.plist` names them.
    private static func keepAlive(_ value: Any?) -> Set<KeepAlive> {
        guard let rules = value as? [String: Any] else {
            return value as? Bool == true ? [.always] : []
        }
        var keepAlive: Set<KeepAlive> = []
        for (name, rule) in rules {
            /// Each of the things that a rule names is to be there, or each is not to be.
            var areAll: Bool? {
                let states = Set((rule as? [String: Any] ?? [:]).values.map { $0 as? Bool })
                return states.count == 1 ? states.first ?? nil : nil
            }
            switch name {
            // From when the rules count, not one of them.
            case "AfterInitialDemand": continue
            case "Crashed": keepAlive.insert((rule as? Bool).map(KeepAlive.crash) ?? .other)
            case "SuccessfulExit":
                keepAlive.insert((rule as? Bool).map { .exit(isSuccessful: $0) } ?? .other)
            case "NetworkState":
                keepAlive.insert((rule as? Bool).map { .network(isUp: $0) } ?? .other)
            case "PathState": keepAlive.insert(areAll.map { .files(areThere: $0) } ?? .other)
            case "OtherJobEnabled":
                keepAlive.insert(areAll.map { .otherServices(areOn: $0) } ?? .other)
            default: keepAlive.insert(.other)
            }
        }
        // A dictionary without a rule keeps the service by a rule of launchd's own.
        return keepAlive.isEmpty ? [.other] : keepAlive
    }

    private static func time(_ entry: [String: Any]) -> Time? {
        var time = Time()
        for (key, value) in entry {
            guard let number = value as? Int else { return nil }
            switch key {
            case "Minute" where (0...59).contains(number): time.minute = number
            case "Hour" where (0...23).contains(number): time.hour = number
            case "Day" where (1...31).contains(number): time.day = number
            // Sunday is both 0 and 7.
            case "Weekday" where (0...7).contains(number):
                time.weekday = number == 0 ? 7 : number
            case "Month": time.month = number
            default: return nil
            }
        }
        return time
    }
}
