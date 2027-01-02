/// Sends what the engine wants told: by the switch of its kind, and with the permission of the user, who is asked at the
/// first moment that something would be sent and never again (plan 07, D5).
@MainActor
public final class Notifier: NoticeSender {
    private let center: any NoticeCenter
    private let settings: SettingsStore
    /// The one time that macOS asks. It goes on also when nobody waits for it any more.
    private var question: Task<Bool, Never>?

    public init(_ center: any NoticeCenter, settings: SettingsStore) {
        self.center = center
        self.settings = settings
    }

    public func send(_ notice: Notice) async -> NoticeAnswer {
        guard isWanted(notice.kind.subject) else { return .notSent }
        switch await center.permission() {
        case .allowed: return await center.send(notice) ? .sent : .notSent
        case .refused: return .notSent
        case .notAsked: return await isAllowed() ? .lookAgain : .notSent
        }
    }

    public nonisolated func isWanted(_ subject: Notice.Subject) -> Bool {
        switch subject {
        case .overload: settings.now.tellsOfOverload
        case .health: settings.now.tellsOfHealth
        }
    }

    /// What the user answers. No when the task is cancelled before they do: to wait for a task does not end with that,
    /// to wait for a stream does.
    private func isAllowed() async -> Bool {
        let question = question ?? Task { [center] in await center.ask() }
        self.question = question
        let (answers, giver) = AsyncStream.makeStream(of: Bool.self)
        Task { giver.yield(await question.value) }
        for await answer in answers { return answer }
        return false
    }
}
