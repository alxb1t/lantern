@preconcurrency import Darwin

/// What this process costs, as the system counts it.
///
/// A tool counts with its CPU time from the moment that the runner has asked for its end, also `ps`, which runs as
/// root. What macOS does for the process elsewhere is in no figure: launchd that answers `launchctl`, for one.
///
/// The main thread's part of the CPU time is read by the thread's port, from any thread. The port is taken where the
/// reader is made, and only the main thread gives its own: a reader that is made elsewhere says nothing of it.
public struct OwnCostReader: Reader {
    private let mainThread: mach_port_t?

    public init() {
        // A name of the port that macOS keeps for the thread: nothing has to be given back.
        mainThread = pthread_main_np() != 0 ? pthread_mach_thread_np(pthread_self()) : nil
    }

    public func read() -> Reading<Cost> {
        var cost: Cost?
        if let own = cpuTime(of: RUSAGE_SELF), let tools = cpuTime(of: RUSAGE_CHILDREN),
            let memory = memory()
        {
            cost = Cost(
                own: own, tools: tools, mainThread: mainThreadTime() ?? .zero,
                memoryBytes: Int(memory.phys_footprint),
                mostMemoryBytes: Int(memory.ledger_phys_footprint_peak))
        }
        return Reading(cost, how: "getrusage, task_info, thread_info")
    }

    private func mainThreadTime() -> Duration? {
        guard let mainThread else { return nil }
        var info = thread_basic_info_data_t()
        let words = MemoryLayout<thread_basic_info_data_t>.size / MemoryLayout<natural_t>.size
        var count = mach_msg_type_number_t(words)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: words) {
                thread_info(mainThread, thread_flavor_t(THREAD_BASIC_INFO), $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        return [info.user_time, info.system_time].reduce(Duration.zero) {
            $0 + .seconds($1.seconds) + .microseconds($1.microseconds)
        }
    }

    private func cpuTime(of who: Int32) -> Duration? {
        var usage = rusage()
        guard getrusage(who, &usage) == 0 else { return nil }
        return [usage.ru_utime, usage.ru_stime].reduce(Duration.zero) {
            $0 + .seconds($1.tv_sec) + .microseconds($1.tv_usec)
        }
    }

    private func memory() -> task_vm_info_data_t? {
        var info = task_vm_info_data_t()
        // The system counts the size in words of 4 bytes.
        let words = MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size
        var count = mach_msg_type_number_t(words)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: words) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? info : nil
    }
}
