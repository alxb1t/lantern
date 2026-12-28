import Foundation
import Synchronization

/// Asks one reader, on a queue of its own, away from the main thread and from the threads that Swift shares out.
///
/// A reading inside the process has no time limit of its own, and one that hangs holds its thread for good. It then
/// holds up nothing else: who asked goes on after `patience`, and the reader is not asked again until it has answered.
/// So a reader that hangs costs one thread, and never a second one.
final class Asker<Value: Sendable>: Sendable {
    private let reader: any Reader<Value>
    private let patience: Duration
    private let queue = DispatchQueue(label: "lantern.reading.\(Value.self)")
    private let isOut = Mutex(false)

    init(_ reader: any Reader<Value>, patience: Duration = Limits.patience) {
        self.reader = reader
        self.patience = patience
    }

    /// What the reader gives. Nothing also when it gives nothing in time, or is still out from an earlier time.
    func ask() async -> Value? {
        let isFree = isOut.withLock { isOut in
            defer { isOut = true }
            return !isOut
        }
        guard isFree else { return nil }

        let (answers, giver) = AsyncStream.makeStream(of: Value?.self)
        queue.async { [self] in
            let answer = reader.read().value
            isOut.withLock { $0 = false }
            giver.yield(answer)
        }
        let limit = Task {
            try await Task.sleep(for: patience, clock: .suspending)
            giver.yield(nil)
        }
        defer { limit.cancel() }
        // The first of the two counts. Nothing comes when this task is cancelled.
        for await answer in answers { return answer }
        return nil
    }
}
