import LanternPretend
import Testing

@testable import LanternKit
@testable import LanternLook

/// The model that is there, and none while the window is closed.
@MainActor private final class Held { var model: WindowModel? }

/// An app whose engine was refused: a view says all it has at the first turn of its following, and no more. One that is
/// cancelled before that turn says nothing, so that the session still says it at the next opening.
@MainActor @Test(.timeLimit(.minutes(1)), arguments: Topic.allCases)
func aFollowingCancelledBeforeItBeginsLeavesTheViewToBeShownByTheNext(view: Topic) async throws {
    let held = Held()
    let sessions = WindowSessions(
        AppEngine { throw RecordError.inUse }, outside: .pretend(), announce: { _ in },
        model: { held.model })
    // As a close that comes before it has begun: the view is left, and there is no model.
    let never = sessions.following(view)
    sessions[view].leave()
    never.cancel()
    await never.value

    // Opened again.
    let opened = WindowModel(WindowContent(Overview()), view: view, steps: WindowSteps())
    held.model = opened
    let following = sessions.following(view)
    defer { following.cancel() }

    try await tryUntil("the \(view.name) view to have what it shows") {
        switch view {
        case .load: opened.load != nil
        case .hogs: opened.hogs != nil
        case .disk: opened.disk != nil
        case .health: opened.health != nil
        }
    }
}
