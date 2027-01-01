/// Does this work, and waits for its end. A cancel of the caller asks the work to end, and from then on it is waited
/// for no longer than `bound`: then this returns, whatever has not (plan 12, D5). Some waits take no cancel, such as
/// one for macOS to call back.
func waitForTheEnd<C: Clock<Duration>>(
    within bound: Duration, by clock: C, of work: @escaping @Sendable () async -> Void
) async {
    let (ends, end) = AsyncStream.makeStream(of: Void.self)
    let working = Task {
        await work()
        end.yield()
    }
    await withTaskCancellationHandler {
        // In a task of its own: a wait for a stream ends with the cancel of who waits, and this one must not.
        await Task { for await _ in ends { return } }.value
    } onCancel: {
        working.cancel()
        Task {
            try? await clock.sleep(for: bound)
            end.yield()
        }
    }
}
