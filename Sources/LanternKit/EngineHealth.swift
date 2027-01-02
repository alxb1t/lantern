extension Engine {
    /// The days that a trend can show: 52 weeks, today among them.
    private static var daysOfTrends: Int { HealthTrend.weeks * 7 }

    /// All that the Health view is made of. A record that cannot be read is as one without a history; that it cannot be
    /// is told when a row is written.
    public var healthHistory: HealthHistory {
        var history = HealthHistory(health: health, isAsked: isHealthAsked)
        do {
            let days = try healthTrend(days: Self.daysOfTrends)
            history.began = try record.healthBegan()
            history.days = days
        } catch {}
        return history
    }
}
