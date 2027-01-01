import Foundation
import LanternKit

/// The notifications that are drawn, with the figures of their frame. The app's own words are made of them.
public enum NoticeScene {
    /// The frame has the two of them, one under the other. That of the file, without the appearance.
    public static let frame = "notifications"

    /// From the top down.
    public static var notices: [Notice] { [overload, battery] }

    private static var overload: Notice {
        let helper = ProcessUse(
            name: "swiftpm-testing-helper", app: "Swift", cpuTime: .seconds(112),
            over: .seconds(100), residentBytes: 322_122_547)
        return Notice(
            overload: Load(oneMinute: 189, fiveMinutes: 189, fifteenMinutes: 189, cores: 10),
            lasted: .seconds(300), heaviest: helper,
            stretch: DateInterval(start: PopoverScene.date((14, 27, 0)), duration: 300))
    }

    private static var battery: Notice {
        let battery = Battery(cycles: 251, capacityPercent: 78, condition: "Service Recommended")
        return Notice(
            .battery,
            of: Health(battery: Dated(battery, date: PopoverScene.date((14, 32, 0)))))
    }
}
