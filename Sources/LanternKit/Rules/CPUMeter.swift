/// Tells how much CPU time each process gained between two readings.
struct CPUMeter {
    private struct Last {
        let time: Duration
        let cpuTimes: [Int32: Duration]
    }
    private var last: Last?

    /// What was used since the last reading, by name. Nothing when there was none: then nobody can say what is new.
    mutating func usage(of processes: [RunningProcess], at time: Duration) -> Usage? {
        let before = last
        last = Last(
            time: time,
            cpuTimes: Dictionary(processes.map { ($0.id, $0.cpuTime) }) { first, _ in first })
        guard let before, time > before.time else { return nil }

        let apps = AppFinder(processes)
        var usage = Usage(over: time - before.time)
        for process in processes {
            let gained = gain(of: process, since: before.cpuTimes[process.id])
            usage.add(
                process.name, app: gained > .zero ? apps.app(of: process) : nil, cpuTime: gained,
                residentBytes: process.residentBytes)
        }
        return usage
    }

    /// `ps` does not say when a process began. A number that was not there at the last reading is a process born
    /// since, and all of its time counts. So is one with less time than before: its number was used again. Another
    /// program under the same number with more time cannot be told from the same process: it gains the difference,
    /// which is never too much.
    private func gain(of process: RunningProcess, since before: Duration?) -> Duration {
        guard let before, before <= process.cpuTime else { return process.cpuTime }
        return process.cpuTime - before
    }
}
