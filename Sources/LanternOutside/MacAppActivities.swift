import AppKit
import LanternKit

/// Tells macOS what the app does (plan 12, D10).
@MainActor
public final class MacAppActivities: AppActivities {
    public init() {}

    public func begin(_ activity: AppActivity) -> any NSObjectProtocol {
        // The Mac still sleeps when it wants to, with either.
        switch activity {
        case .background:
            ProcessInfo.processInfo.beginActivity(
                options: .background, reason: "The load is read each minute")
        case .user:
            ProcessInfo.processInfo.beginActivity(
                options: .userInitiatedAllowingIdleSystemSleep, reason: "Lantern is on screen")
        }
    }

    public func end(_ begun: any NSObjectProtocol) {
        ProcessInfo.processInfo.endActivity(begun)
    }
}
