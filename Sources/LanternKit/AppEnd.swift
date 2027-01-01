import Foundation

/// How the app ends once its work is over: by an answer to macOS where macOS has asked it to end and waits, else by
/// itself. The work is the engine's run, which is over a few seconds after it is cancelled at the latest
/// (`AppEngine.run`).
@MainActor
public final class AppEnd {
    private var work: Task<Void, Never>?
    private var isAsked = false
    private var isOver = false

    public nonisolated init() {}

    /// Waits for the end of the work, which these signals ask for too, and then calls `answer` or `terminate`.
    public func follow(
        _ work: Task<Void, Never>, cancelledBy signals: [Int32],
        answer: @escaping @MainActor () -> Void, terminate: @escaping @MainActor () -> Void
    ) {
        self.work = work
        Task {
            try? await work.value(cancelledBy: signals)
            isOver = true
            if isAsked { answer() } else { terminate() }
        }
    }

    /// macOS asks the app to end. Whether it is to wait for the answer: not when there is no work, or it is over.
    public func ask() -> Bool {
        guard let work, !isOver else { return false }
        isAsked = true
        work.cancel()
        return true
    }
}
