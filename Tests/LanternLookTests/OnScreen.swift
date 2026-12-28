import Foundation
import Testing

/// What macOS shows on a screen. That is tried on GitHub's Mac alone, where nobody looks at it: on a Mac that is in use it
/// would open in front of the user and take the keyboard. One after the other, for they share the screen and the keyboard.
@Suite(
    .serialized,
    .enabled(if: ProcessInfo.processInfo.environment["CI"] != nil, "It opens a window"))
struct OnScreen {}
