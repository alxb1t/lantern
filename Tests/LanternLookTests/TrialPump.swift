// The words and the arithmetic of the trials of a window: nothing here needs a window.

/// A wait whose time is over ends its test with this: what did nothing, and what the window had then.
struct RanOut: Error, CustomStringConvertible {
    let description: String
}

/// Whether a pump of the loop took more than twice the time that it was given and a second more: something held the
/// main thread then. It is there to name a wait that hangs, and for a short pump on a busy Mac twice its time is
/// nothing.
func tookTooLong(_ took: Duration, for given: Duration) -> Bool { took > given * 2 + .seconds(1) }

/// A key of a trial by its name, from the code that macOS gives it.
func keyName(_ code: UInt16, shift: Bool = false) -> String {
    let names: [UInt16: String] = [
        36: "Return", 48: "Tab", 49: "Space", 53: "Escape", 115: "Home", 116: "Page Up",
        119: "End", 121: "Page Down", 123: "Left", 124: "Right", 125: "Down", 126: "Up",
    ]
    let name = names[code] ?? "key \(code)"
    return shift ? "Shift-\(name)" : name
}
