/// What a session has asked for and waits for, such as a question to the engine or a pause, until each is over.
@MainActor
final class Errands {
    private var tasks: [Int: Task<Void, Never>] = [:]
    private var number = 0

    func run(_ work: @escaping @MainActor () async -> Void) {
        number += 1
        let number = number
        tasks[number] = Task { [weak self] in
            await work()
            self?.tasks[number] = nil
        }
    }

    /// Waits until each is over.
    func settled() async {
        while let task = tasks.values.first { await task.value }
    }
}
