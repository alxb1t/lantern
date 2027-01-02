import Darwin
import Synchronization

/// The one place in the package that starts a process: one of the three system tools, by its full path,
/// without a shell. It blocks its thread until the tool has ended, and stops it when its time is up
/// (`SystemTool.limit`), or as soon as it has written more than `Limits.mostToolOutput`.
public struct SystemToolRunner: ToolRunner {
    private let root: String
    /// One limit for every tool, in place of each one's own: for the tests.
    private let oneLimit: Duration?

    public init() {
        self.init(toolsUnder: "", limit: nil)
    }

    /// For the tests alone: the same three tools, looked for below a folder that holds stand-ins.
    init(toolsUnder root: String, limit: Duration?) {
        self.root = root
        oneLimit = limit
    }

    func limit(of tool: SystemTool) -> Duration { oneLimit ?? tool.limit }

    public func run(_ tool: SystemTool) -> ToolOutcome {
        let end = SuspendingClock.now + limit(of: tool)
        guard let started = start(tool) else { return .notStarted }
        defer { close(started.output) }
        guard let output = started.readAll(until: end), let status = started.status(until: end)
        else {
            started.stop()
            return .late
        }
        return status == 0
            ? .output(String(decoding: output, as: UTF8.self)) : .failed(status)
    }

    private func start(_ tool: SystemTool) -> StartedTool? {
        letGoOfTheStopped()

        var pipeEnds: [Int32] = [-1, -1]
        guard pipe(&pipeEnds) == 0 else { return nil }
        defer { close(pipeEnds[1]) }

        var files: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&files)
        defer { posix_spawn_file_actions_destroy(&files) }
        posix_spawn_file_actions_addopen(&files, STDIN_FILENO, "/dev/null", O_RDONLY, 0)
        posix_spawn_file_actions_adddup2(&files, pipeEnds[1], STDOUT_FILENO)
        posix_spawn_file_actions_addopen(&files, STDERR_FILENO, "/dev/null", O_WRONLY, 0)

        // A process group of its own: `system_profiler` starts a helper, which is stopped with it.
        // And no other open file of the app: a tool started beside this one would hold its pipe open.
        var attributes: posix_spawnattr_t?
        posix_spawnattr_init(&attributes)
        defer { posix_spawnattr_destroy(&attributes) }
        // Every signal at its default and none held back: the app ignores SIGINT and SIGTERM, and a tool that took
        // that over could not be ended by them.
        var all = sigset_t()
        sigfillset(&all)
        posix_spawnattr_setsigdefault(&attributes, &all)
        var none = sigset_t()
        sigemptyset(&none)
        posix_spawnattr_setsigmask(&attributes, &none)
        let flags =
            POSIX_SPAWN_SETPGROUP | POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETSIGDEF
            | POSIX_SPAWN_SETSIGMASK
        posix_spawnattr_setflags(&attributes, Int16(flags))

        let path = root + tool.program.rawValue
        // One language for all: a Mac set to another writes 7,25 where this reads 7.25.
        let environment = [strdup("LC_ALL=en_US.UTF-8"), nil]
        let arguments = ([path] + tool.arguments).map { strdup($0) } + [nil]
        defer { for text in environment + arguments { free(text) } }

        var id: pid_t = 0
        guard posix_spawn(&id, path, &files, &attributes, arguments, environment) == 0 else {
            close(pipeEnds[0])
            return nil
        }
        return StartedTool(id: id, output: pipeEnds[0])
    }
}

/// A tool that runs, and the end of the pipe that it writes into.
private struct StartedTool {
    let id: pid_t
    let output: Int32

    /// All that the tool writes, or nothing when it is not done by then or writes more than it may.
    func readAll(until end: SuspendingClock.Instant) -> [UInt8]? {
        var all: [UInt8] = []
        var piece = [UInt8](repeating: 0, count: 65_536)
        while SuspendingClock.now < end {
            let left = SuspendingClock.now.duration(to: end)
            var waiting = pollfd(fd: output, events: Int16(POLLIN), revents: 0)
            // Nothing yet, or a signal came between: the time that is left decides.
            guard poll(&waiting, 1, left.timeForPoll) > 0 else { continue }
            let count = read(output, &piece, piece.count)
            if count == 0 { return all }
            if count > 0 { all += piece[..<count] }
            if all.count > Limits.mostToolOutput { return nil }
        }
        return nil
    }

    /// The exit code, or the number of the signal that ended the tool, below zero. Nothing when it still
    /// runs by then.
    func status(until end: SuspendingClock.Instant) -> Int32? {
        repeat {
            var status: Int32 = 0
            if waitpid(id, &status, WNOHANG) == id {
                let signal = status & 0x7f
                return signal == 0 ? (status >> 8) & 0xff : -signal
            }
            usleep(1_000)
        } while SuspendingClock.now < end
        return nil
    }

    /// Ends the tool and all of its group. This signal cannot be ignored, and a tool that only reads has
    /// nothing to put in order. Its end is not waited for: a tool that hangs inside the system ends later.
    func stop() {
        kill(-id, SIGKILL)
        stopped.withLock { _ = $0.insert(id) }
    }
}

/// The tools that were stopped, by their number. Each stays in the system's list, also when it has ended, until
/// its end is asked for.
private let stopped = Mutex<Set<pid_t>>([])

/// Asks each stopped tool for its end, and forgets those that have ended.
private func letGoOfTheStopped() {
    stopped.withLock { ids in
        ids = ids.filter { waitpid($0, nil, WNOHANG) == 0 }
    }
}
