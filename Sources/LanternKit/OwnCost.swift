@preconcurrency import Darwin

/// What this process costs, as the system counts it.
///
/// A tool counts with its CPU time from the moment that the runner has asked for its end, also `ps`, which runs as
/// root. What macOS does for the process elsewhere is in no figure: launchd that answers `launchctl`, for one.
public struct OwnCostReader: Reader {
    public init() {}

    public func read() -> Reading<Cost> {
        var cost: Cost?
        if let own = cpuTime(of: RUSAGE_SELF), let tools = cpuTime(of: RUSAGE_CHILDREN),
            let memory = memory()
        {
            cost = Cost(
                own: own, tools: tools, memoryBytes: Int(memory.phys_footprint),
                mostMemoryBytes: Int(memory.ledger_phys_footprint_peak))
        }
        return Reading(cost, how: "getrusage, task_info")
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
