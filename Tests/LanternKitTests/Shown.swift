// What the tests wait with: what a session showed, and one way to wait for what is not there yet.

/// What a session showed, in its order. Its `show` appends to `all`.
@MainActor
final class Shown<Content> {
    var all: [Content] = []
    var last: Content? { all.last }

    /// Waits until what was shown last is so. Before anything is shown nothing is. It has no limit of its own.
    func wait(until isSo: (Content) -> Bool) async throws {
        try await LanternKitTests.wait { all.last.map(isSo) ?? false }
    }
}

/// A wait with a limit found its time over before what it waited for was so.
struct StillWaiting: Error {}

/// Looks again and again until this is so, on the actor of the test, with a pause between.
///
/// Without a limit it goes on for as long as the test does. It ends a wait for what never comes only by the cancelling
/// of its task, which makes the pause throw: so a test that may wait for good has a `.timeLimit`. With a limit it
/// throws `StillWaiting` when that is over, and who calls it says what did not come.
func wait(
    isolation: isolated (any Actor)? = #isolation, within limit: Duration? = nil,
    every pause: Duration = .milliseconds(5), until isSo: () async throws -> Bool
) async throws {
    let end = limit.map { ContinuousClock.now + $0 }
    while try await !isSo() {
        if let end, ContinuousClock.now >= end { throw StillWaiting() }
        try await Task.sleep(for: pause)
    }
}
