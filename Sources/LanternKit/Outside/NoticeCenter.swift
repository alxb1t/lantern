/// Whether the user lets Lantern send notifications.
public enum NoticePermission: Equatable, Sendable {
    case notAsked, allowed, refused
}

/// The notifications of macOS. The app gives the real form, and a test a pretend one. No session may let the real one reach
/// the question of macOS (plan 07, D4).
@MainActor
public protocol NoticeCenter: AnyObject {
    func permission() async -> NoticePermission
    /// Has macOS ask the user, who may take hours to answer. Whether they allow it.
    func ask() async -> Bool
    /// Whether macOS has taken it.
    func send(_ notice: Notice) async -> Bool
    /// Says from now on what a click on a notification opens, also on the one that has started the app.
    func listen(_ open: @escaping @MainActor (NoticeTarget) -> Void)
}

/// What became of a notification that the engine wants to be sent.
public enum NoticeAnswer: Equatable, Sendable {
    case sent
    /// The user does not want it, or macOS did not take it.
    case notSent
    /// The user has allowed them just now. It may have taken long, so the engine looks again at what there is to tell.
    case lookAgain
}

/// Through which the engine tells the user.
public protocol NoticeSender: Sendable {
    /// Whether the user wants to be told of this at this moment. It costs nothing, so it is asked before there is a look for
    /// what to tell. `send` has the last word, for the user may change their mind meanwhile.
    nonisolated func isWanted(_ subject: Notice.Subject) -> Bool
    /// It returns soon after its task is cancelled, also while the user is still being asked.
    func send(_ notice: Notice) async -> NoticeAnswer
}

extension NoticeSender {
    /// A sender without switches wants all of them.
    public nonisolated func isWanted(_ subject: Notice.Subject) -> Bool { true }
}

/// The one of a trial, and of a program without a bundle, which has no notifications: it says what the app would send.
@MainActor
public final class SpokenNoticeCenter: NoticeCenter {
    private let say: @MainActor (String) -> Void

    public init(say: @escaping @MainActor (String) -> Void) { self.say = say }

    public func permission() async -> NoticePermission { .allowed }
    public func ask() async -> Bool { true }
    public func send(_ notice: Notice) async -> Bool {
        say("Would notify: \(notice.title). \(notice.text)")
        return true
    }
    public func listen(_ open: @escaping @MainActor (NoticeTarget) -> Void) {}
}
