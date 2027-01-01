import Foundation

// The words, the arithmetic and the waits of the trials of a window: nothing here needs a window.

/// A wait whose time is over ends its test with this: what did nothing, and what the window had then.
struct RanOut: Error, CustomStringConvertible {
    let description: String
}

/// Whether a pump of the loop took more than twice the time that it was given: something held the main thread then
/// (plan 13, D11).
func tookTooLong(_ took: Duration, for given: Duration) -> Bool { took > given * 2 }

/// A key of a trial by its name, from the code that macOS gives it.
func keyName(_ code: UInt16, shift: Bool = false) -> String {
    let names: [UInt16: String] = [
        36: "Return", 48: "Tab", 49: "Space", 53: "Escape", 115: "Home", 116: "Page Up",
        119: "End", 121: "Page Down", 123: "Left", 124: "Right", 125: "Down", 126: "Up",
    ]
    let name = names[code] ?? "key \(code)"
    return shift ? "Shift-\(name)" : name
}

/// The line of the log for a pump that took too long, and none for one that did not. A slow Mac is no failure, so it is
/// no issue (plan 13, D11).
func slowPump(_ name: String, in test: String, took: Duration, given: Duration) -> String? {
    guard tookTooLong(took, for: given) else { return nil }
    return "The pump for \(name) in the test \(test) took \(took), more than twice its \(given)"
}

/// Does this again and again until it has had its effect. Where it has had none in its time, the test ends here, with
/// the name of the step and what there was then.
@MainActor
func tryUntil(
    _ name: String, within limit: Duration = .seconds(8), every pause: Duration = .milliseconds(50),
    state: @MainActor () -> String = { "" }, until isDone: @MainActor () async throws -> Bool,
    by act: @MainActor () throws -> Void = {}
) async throws {
    let end = ContinuousClock.now + limit
    while try await !isDone() {
        guard ContinuousClock.now < end else {
            let words = "\(name): nothing came of it in \(limit). \(state())"
            throw RanOut(description: words.trimmingCharacters(in: .whitespaces))
        }
        try act()
        try await Task.sleep(for: pause)
    }
}

/// Waits for what comes by itself, however late. Where it does not come, the test ends here with its name.
@MainActor
func wait(
    for name: String, within limit: Duration = .seconds(20),
    until isSo: @MainActor () throws -> Bool
) async throws {
    try await tryUntil(name, within: limit, every: .milliseconds(20), until: { try isSo() })
}

/// The smallest time that a pump of the loop runs, and how long the loop has to lie with nothing to do before what a
/// click or a key asked for is taken to be done.
let pumpAtLeast: Duration = .milliseconds(150)
let pumpQuiet: Duration = .milliseconds(50)

/// How long the loop lay with nothing to do in one slice of a pump: the length of its wait, where that was the only
/// wait that something ended, and what ended it was the end of the slice. Else nothing. That the slice ran out of time
/// is not enough: a timer that fires late in it and takes long leaves it timed out too, but woke the loop before its end.
func quietOfSlice(
    isTimedOut: Bool, wakes: Int, woke: Duration, of slice: Duration, waited: Duration
) -> Duration {
    isTimedOut && wakes == 1 && woke >= slice ? waited : .zero
}

/// Whether a pump is over. Its full time ends it. It ends early when the work has been done and the loop has since lain
/// a quiet stretch with nothing to do.
func pumpIsOver(ran: Duration, of given: Duration, isWorkDone: Bool, quiet: Duration) -> Bool {
    ran >= given || (isWorkDone && ran >= pumpAtLeast && quiet >= pumpQuiet)
}
