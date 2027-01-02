import Foundation

/// What the app tells macOS that it does. By it macOS treats the app's timers, its reading and its writing, and naps
/// it or not (plan 12, D10).
public enum AppActivity: Equatable, Sendable {
    /// No screen is open: the least that keeps the readings on time.
    case background
    /// The popover or the window is open: work that the user waits for. The Mac may still sleep.
    case user
}

/// Where the app says it: to macOS, or in a test to a pretend one.
@MainActor
public protocol AppActivities: AnyObject {
    /// Begins one, which goes on until it is ended by what this gives.
    func begin(_ activity: AppActivity) -> any NSObjectProtocol
    func end(_ begun: any NSObjectProtocol)
}

/// Keeps one activity going, by whether a screen is open. The next one is begun before the last is ended, so that there
/// is no moment without one.
@MainActor
final class ScreenActivity {
    private var activities: (any AppActivities)?
    private var screens = 0
    private var going: (activity: AppActivity, begun: any NSObjectProtocol)?

    nonisolated init() {}

    /// From here on these are told.
    func tell(_ activities: any AppActivities) {
        self.activities = activities
        settle()
    }

    func screenOpened() {
        screens += 1
        settle()
    }

    func screenClosed() {
        screens -= 1
        settle()
    }

    private func settle() {
        guard let activities else { return }
        let wanted: AppActivity = screens > 0 ? .user : .background
        guard going?.activity != wanted else { return }
        let begun = activities.begin(wanted)
        if let going { activities.end(going.begun) }
        going = (wanted, begun)
    }
}
