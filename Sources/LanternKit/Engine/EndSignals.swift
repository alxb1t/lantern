import Foundation

extension Task {
    /// Waits for the task, and cancels it when one of these signals comes, such as that of Ctrl-C: so a program that is
    /// told to end leaves all in order.
    package func value(cancelledBy signals: [Int32]) async throws -> Success {
        let sources = signals.map { number in
            // Without this the signal ends the program before its source hears of it.
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number)
            source.setEventHandler { cancel() }
            source.resume()
            return source
        }
        defer { for source in sources { source.cancel() } }
        return try await value
    }
}
