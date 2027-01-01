import Darwin

/// What the thread of a scan asks of the system for itself (plan 05, D8). A scan has a thread of its own, so that no
/// other work gets its priority, or its policy.
package enum ScanThread {
    /// Gives the calling thread the lowest priority there is, for the processor and for the disk, and has nothing
    /// fetched for it. It stays so until the thread ends.
    package static func lowerPriority() {
        setpriority(PRIO_DARWIN_THREAD, 0, PRIO_DARWIN_BG)
        // Nothing that is not on this Mac is fetched for it (plan 11, R2-2): the list of a folder of a cloud provider
        // that is not downloaded is then refused with `EDEADLK`, where the system would else download it.
        setiopolicy_np(
            IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_THREAD,
            IOPOL_MATERIALIZE_DATALESS_FILES_OFF)
    }

    /// What the calling thread has used of the processor since it began.
    package static var cpuTime: Duration {
        var time = timespec()
        clock_gettime(CLOCK_THREAD_CPUTIME_ID, &time)
        return .seconds(time.tv_sec) + .nanoseconds(time.tv_nsec)
    }
}
