/// The session of a view, as the window keeps it.
@MainActor
public protocol ViewSession {
    /// Lasts for as long as the view is seen, until its task is cancelled.
    func follow() async
    /// The view is left, or the window closes.
    func leave()
}

extension LoadSession: ViewSession {}
extension HogsSession: ViewSession {}
extension DiskSession: ViewSession {}
extension HealthSession: ViewSession {}
