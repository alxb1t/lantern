import Foundation

// The words of the notifications: `docs/design/SPEC.md`, section 6, with the figures of the moment.

extension Notice {
    /// `stretch` is the time for which the load has been above the limit of the overload, up to now.
    public init(overload load: Load, lasted: Duration, heaviest: ProcessUse?, stretch: DateInterval)
    {
        let first = "Load \(Load.words(for: load.oneMinute)) on \(load.cores) cores."
        let second = heaviest.map { " Heaviest: \($0.name.shortName), \($0.cpuInWords) CPU." } ?? ""
        self.init(
            kind: .overload, title: "Overloaded for \(Int(lasted / .seconds(60))) minutes",
            text: first + second, target: .peak(stretch))
    }

    public init(_ warning: HealthWarning, of health: Health) {
        let (title, text) = Self.words(warning, of: health)
        self.init(kind: .health(warning), title: title, text: text, target: .health)
    }

    private static func words(_ warning: HealthWarning, of health: Health) -> (String, String) {
        switch warning {
        case .battery: Battery.noticeWords(health.battery?.value)
        case .selfTest: Drive.selfTestNoticeWords
        case .wear: Drive.wearNoticeWords(health.drive?.value)
        case .heat: Heat.noticeWords
        case .memory: MemoryUse.noticeWords(health.memory?.value)
        }
    }
}
