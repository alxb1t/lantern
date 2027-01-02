import Foundation
import LanternKit
import UserNotifications

/// The notifications of macOS. Only an app in a bundle has them: without one the first word to macOS ends the program.
@MainActor
public final class MacNoticeCenter: NSObject, NoticeCenter, UNUserNotificationCenterDelegate {
    private var open: @MainActor (NoticeTarget) -> Void = { _ in }
    private let say: @MainActor (String) -> Void

    public init(say: @escaping @MainActor (String) -> Void) {
        self.say = say
        super.init()
    }

    public func permission() async -> NoticePermission {
        switch await Self.status() {
        case .notDetermined: .notAsked
        case .denied: .refused
        default: .allowed
        }
    }

    public func ask() async -> Bool {
        let (isAllowed, error) = await Self.askTheUser()
        if let error { say("macOS did not ask about notifications: \(error)") }
        return isAllowed
    }

    public func send(_ notice: Notice) async -> Bool {
        guard let error = await Self.add(notice) else { return true }
        say("macOS did not take a notification: \(error)")
        return false
    }

    public func listen(_ open: @escaping @MainActor (NoticeTarget) -> Void) {
        self.open = open
        UNUserNotificationCenter.current().delegate = self
    }

    // macOS answers on a thread of its own, so none of these belongs to the main one. An error goes back as words, to be
    // said on it.

    nonisolated private static func status() async -> UNAuthorizationStatus {
        await withCheckedContinuation { answer in
            UNUserNotificationCenter.current().getNotificationSettings {
                answer.resume(returning: $0.authorizationStatus)
            }
        }
    }

    nonisolated private static func askTheUser() async -> (Bool, String?) {
        await withCheckedContinuation { answer in
            // No sound, and no number on an icon.
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) {
                isAllowed, error in
                answer.resume(returning: (isAllowed, error.map { "\($0)" }))
            }
        }
    }

    /// Nothing when macOS has taken it.
    nonisolated private static func add(_ notice: Notice) async -> String? {
        let content = UNMutableNotificationContent()
        content.title = notice.title
        content.body = notice.text
        content.userInfo = notice.target.entries
        let request = UNNotificationRequest(
            identifier: UUID().uuidString, content: content, trigger: nil)
        return await withCheckedContinuation { answer in
            UNUserNotificationCenter.current().add(request) {
                answer.resume(returning: $0.map { "\($0)" })
            }
        }
    }

    /// Also while a window of Lantern is in front.
    nonisolated public func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler show: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        show([.banner, .list])
    }

    /// A click on one.
    nonisolated public func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler done: @escaping () -> Void
    ) {
        let entries = response.notification.request.content.userInfo as? [String: String]
        if response.actionIdentifier == UNNotificationDefaultActionIdentifier,
            let target = entries.flatMap(NoticeTarget.init)
        {
            Task { @MainActor in self.open(target) }
        }
        done()
    }
}
