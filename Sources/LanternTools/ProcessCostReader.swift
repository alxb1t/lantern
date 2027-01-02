import Darwin
import LanternKit

/// What a process of the same user has used, by its number: `proc_pid_rusage`.
public struct ProcessUsageReader: Sendable {
    public init() {}

    /// Nothing when there is no process of that number, or it has ended.
    public func read(_ process: Int32) -> ProcessUsage? {
        var info = rusage_info_v4()
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(process, RUSAGE_INFO_V4, $0)
            }
        }
        var base = mach_timebase_info_data_t()
        guard result == 0, mach_timebase_info(&base) == KERN_SUCCESS else { return nil }
        // Every time here is in ticks of the mach clock, also the CPU times, for which the header names no unit: they
        // are not nanoseconds but on an Intel chip. A test on a real Mac holds them against `getrusage`.
        let timebase = Timebase(numer: base.numer, denom: base.denom)
        // The clock of those ticks stands still while the Mac sleeps.
        let age = mach_absolute_time() - info.ri_proc_start_abstime
        return ProcessUsage(
            age: timebase.duration(of: age),
            cost: Cost(
                own: timebase.duration(of: info.ri_user_time + info.ri_system_time),
                tools: timebase.duration(of: info.ri_child_user_time + info.ri_child_system_time),
                memoryBytes: Int(info.ri_phys_footprint),
                mostMemoryBytes: Int(info.ri_lifetime_max_phys_footprint)))
    }
}
