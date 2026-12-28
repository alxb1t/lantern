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

    public var times: [Time]
    /// In seconds.
    public var interval: Int?
    public var runsAtLoad: Bool
    public var watchesFiles: Bool
    public var isKeptRunning: Bool
    /// It starts for a reason that there are no words for.
    public var hasOtherStart: Bool

    public init(
        times: [Time] = [], interval: Int? = nil, runsAtLoad: Bool = false,
        watchesFiles: Bool = false, isKeptRunning: Bool = false, hasOtherStart: Bool = false
    ) {
        self.times = times
        self.interval = interval
        self.runsAtLoad = runsAtLoad
        self.watchesFiles = watchesFiles
        self.isKeptRunning = isKeptRunning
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
        self.init(
            times: times.compactMap(\.self), interval: keys["StartInterval"] as? Int,
            runsAtLoad: keys["RunAtLoad"] as? Bool ?? false,
            watchesFiles: paths.contains { (keys[$0] as? [Any])?.isEmpty == false },
            isKeptRunning: keys["KeepAlive"] is [String: Any]
                || keys["KeepAlive"] as? Bool == true,
            hasOtherStart: keys["StartOnMount"] as? Bool == true || keys["LaunchEvents"] != nil)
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
