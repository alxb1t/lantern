import Darwin

/// What the thread of a scan asks of the system for itself (plan 05, D8). A scan has a thread of its own, so that no
/// other work gets its priority.
enum ScanThread {
    /// Gives the calling thread the lowest priority there is, for the processor and for the disk. It stays so until
    /// the thread ends.
    static func lowerPriority() {
        setpriority(PRIO_DARWIN_THREAD, 0, PRIO_DARWIN_BG)
    }

    /// What the calling thread has used of the processor since it began.
    static var cpuTime: Duration {
        var time = timespec()
        clock_gettime(CLOCK_THREAD_CPUTIME_ID, &time)
        return .seconds(time.tv_sec) + .nanoseconds(time.tv_nsec)
    }
}
