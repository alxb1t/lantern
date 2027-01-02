import Foundation

extension Engine {
    /// The processes that used the most CPU time over the day or the week up to the last whole minute. It is added up
    /// from the rows, which hold the heaviest of each minute: a small, steady process reads low. A record that cannot
    /// be read is here as one without a history.
    public func hogs(over period: HogsPeriod) -> HogsDay {
        let now = time.now.date.timeIntervalSince1970
        let end = Date(timeIntervalSince1970: (now / 60).rounded(.down) * 60)
        do {
            return try record.hogs(over: period, until: end)
        } catch {
            return HogsDay(period: period, end: end)
        }
    }
}
