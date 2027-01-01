import Foundation
import Testing

@testable import LanternKit

/// The signal of a changed window stands for that of Ctrl-C here: by itself it does nothing, so one that comes too
/// early ends no test.
@Test(.timeLimit(.minutes(2))) func aSignalCancelsWhatIsWaitedFor() async throws {
    // Without the signal it ends well after a minute.
    let run = Task { try await Task.sleep(for: .seconds(60)) }
    let sender = Task {
        while true {
            kill(getpid(), SIGWINCH)
            try await Task.sleep(for: .milliseconds(20))
        }
    }
    defer { sender.cancel() }

    await #expect(throws: CancellationError.self) {
        try await run.value(cancelledBy: [SIGWINCH])
    }
}
