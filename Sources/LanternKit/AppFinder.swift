/// Finds the app that a process belongs to, among all the processes of one reading (plan 03, D2).
struct AppFinder {
    /// What Apple's system programs belong to when no app started them.
    static let system = "macOS"
    /// Where macOS keeps its own programs.
    private static let systemFolders = [
        "/System/", "/usr/libexec/", "/usr/sbin/", "/usr/bin/", "/sbin/", "/bin/",
        "/Library/Apple/",
    ]

    private let processes: [Int32: RunningProcess]

    init(_ processes: [RunningProcess]) {
        self.processes = Dictionary(processes.map { ($0.id, $0) }) { first, _ in first }
    }

    /// The app whose bundle holds the program. Outside any bundle, that of the nearest parent that has one. Then
    /// `macOS` for a program of the system, and nothing for any other.
    func app(of process: RunningProcess) -> String? {
        var next: RunningProcess? = process
        // A number is used again: a chain of parents could lead back to where it has been.
        var seen: Set<Int32> = []
        while let one = next, seen.insert(one.id).inserted {
            if let app = bundle(of: one.path) { return app }
            next = processes[one.parent]
        }
        return Self.systemFolders.contains { process.path.hasPrefix($0) } ? Self.system : nil
    }

    /// The outermost bundle on the path: a helper's own lies inside that of its app.
    private func bundle(of path: String) -> String? {
        let ending = ".app"
        return path.split(separator: "/").dropLast().lazy
            .filter { $0.hasSuffix(ending) }
            .map { $0.dropLast(ending.count).cleanedName }
            .first { !$0.isEmpty }
    }
}
