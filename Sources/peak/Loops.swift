import Foundation
import LanternKit
import LanternTools
import Synchronization

/// The busy loops: copies of this program, so that they have its name in the record (plan 03, D12).
final class Copies: BusyLoops {
    struct NotStarted: Error, CustomStringConvertible {
        let description = "A busy loop could not be started"
    }

    /// The first argument of a copy. Behind it: its seconds, and the number of the program that started it.
    static let argument = "loop"

    private let started = Mutex<[pid_t]>([])

    func start(_ count: Int, for duration: Duration) throws {
        // The program that runs now, by its full path: what it was called by may be no more than a name.
        guard let path = Bundle.main.executablePath else { throw NotStarted() }
        let words = [path, Self.argument, "\(duration.components.seconds)", "\(getpid())"]
        let arguments = words.map { strdup($0) } + [nil]
        defer { for text in arguments { free(text) } }
        // A loop needs nothing of the environment.
        let environment: [UnsafeMutablePointer<CChar>?] = [nil]

        try started.withLock { ids in
            for _ in 0..<count {
                var id: pid_t = 0
                guard posix_spawn(&id, path, nil, nil, arguments, environment) == 0 else {
                    throw NotStarted()
                }
                ids.append(id)
            }
        }
    }

    func stop() {
        started.withLock { ids in
            // This signal cannot be ignored, and a loop has nothing to put in order.
            for id in ids { kill(id, SIGKILL) }
            for id in ids { waitpid(id, nil, 0) }
            ids = []
        }
    }
}
