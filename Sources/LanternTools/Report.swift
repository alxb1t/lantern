import Foundation
import LanternKit

extension Mac {
    /// Every value of this Mac, read now, as text: the long lists first, then one line for each value with
    /// how it was read and how long that took. So a terminal ends on the lines, not in a list.
    ///
    /// Of all the folders it reads the size of one, by its path. `user` is the id of the user who asks: the processes of
    /// every other are counted.
    public func report(
        folder: String, user: UInt32, timedBy clock: some Clock<Duration> = ContinuousClock()
    ) -> String {
        // First, before the tools and the walk through the folder raise it.
        let load = Line("load", Timed(self.load, by: clock), words)
        let processes = Timed(self.processes, by: clock)
        let userServices = Timed(self.userServices, by: clock)
        let systemServices = Timed(self.systemServices, by: clock)
        let services = (userServices.value ?? []) + (systemServices.value ?? [])
        let sample = sample(of: services)
        let detail = Timed(by: clock) {
            sample.map { serviceDetail.read($0.label, in: $0.domain) }
                ?? Reading(nil, how: "no service to ask for")
        }
        let oneFolder = Timed(by: clock) { size(of: folder) }
        let ranked = processes.value?.sorted { ($1.cpuTime, $0.id) < ($0.cpuTime, $1.id) }

        let lines = [
            load,
            Line(
                "processes", processes, value: ranked.map { words($0, asked: user) },
                details: ranked.map(heaviest) ?? []
            ),
            Line("user services", userServices, words),
            Line("system services", systemServices, words),
            Line(
                "one service", detail,
                value: sample.flatMap { sample in detail.value.map { words($0, of: sample) } },
                details: detail.value.map(more) ?? []),
            Line("disk", Timed(disk, by: clock), words),
            Line(
                "one folder", oneFolder,
                value: oneFolder.value.map { "\(folder): \(words($0))" },
                details: oneFolder.value.map(more) ?? [folder]),
            Line("power", Timed(power, by: clock), words),
            Line("battery", Timed(battery, by: clock), words),
            Line("SSD", Timed(drive, by: clock), words, details: more),
            Line("heat", Timed(heat, by: clock), { "thermal state \($0)" }),
            Line("degrees", Timed(temperatures, by: clock), words) { $0.families.map(words) },
            Line("memory", Timed(memory, by: clock), words),
            Line("pressure", Timed(pressure, by: clock), { "\($0)" }),
            Line("crashes", Timed(crashes, by: clock), words) {
                $0.unreadable.map { "not readable: \($0)" }
            },
        ]
        return [
            ranked.map(everyProcess),
            services.isEmpty ? nil : everyService(services),
            "What Lantern reads on this Mac\n\n" + text(of: lines),
        ].compactMap(\.self).joined(separator: "\n\n")
    }

    /// Nothing when the folder is not there, or cannot be opened, and when no file of it could be read while something
    /// was refused. An empty one has a size.
    private func size(of folder: String) -> Reading<FolderUse> {
        // Nothing asks the walk to stop, so there is always an answer.
        guard case .read(let use) = folders.measure(folder, goesOn: { true })
        else { return Reading(nil, how: "fts") }
        return Reading(use, how: "fts")
    }

    private func words(_ load: Load) -> String {
        let averages = [load.oneMinute, load.fiveMinutes, load.fifteenMinutes]
            .map { String(format: "%.2f", $0) }
        return "\(averages[0]), \(averages[1]) and \(averages[2]) over 1, 5 and 15 minutes, "
            + "on \(load.cores) cores"
    }

    private func words(_ processes: [RunningProcess], asked user: UInt32) -> String {
        let others = processes.count { $0.user != user }
        return "\(processes.count), \(others) of them of other users"
    }

    private func heaviest(of ranked: [RunningProcess]) -> [String] {
        func rows(_ processes: some Sequence<RunningProcess>) -> [String] {
            processes.map { "  \($0.cpuTime.clock.padded(to: 11, .left))  \($0.name)" }
        }
        return ["the heaviest"] + rows(ranked.prefix(5))
            + ["the heaviest of root's"] + rows(ranked.filter { $0.user == 0 }.prefix(1))
    }

    private func everyProcess(_ ranked: [RunningProcess]) -> String {
        func row(_ time: String, _ id: String, _ user: String, _ program: String) -> String {
            "\(time.padded(to: 12, .left))  \(id.padded(to: 5, .left))  "
                + "\(user.padded(to: 5, .left))  \(program)"
        }
        let rows = ranked.map { row($0.cpuTime.clock, "\($0.id)", "\($0.user)", $0.path) }
        return "Every process, by the CPU time it has used\n\n"
            + ([row("CPU time", "id", "user", "program")] + rows).joined(separator: "\n")
    }

    private func words(_ services: [Service]) -> String {
        let states = services.map(ListedState.init)
        let running = states.count { $0 == .running }
        let idle = states.count { $0 == .idle }
        return "\(services.count): \(running) running, \(idle) idle, "
            + "\(services.count - running - idle) ended with an error or by a signal"
    }

    private func everyService(_ services: [Service]) -> String {
        func row(_ state: String, _ id: String, _ domain: String, _ label: String) -> String {
            "\(state.padded(to: 13))  \(id.padded(to: 5, .left))  \(domain.padded(to: 6))  \(label)"
        }
        let rows = inOrder(services).map { state, service in
            row(
                state.words, service.processID.map { "\($0)" } ?? "",
                service.domain == .system ? "system" : "user", service.label.cleanedName)
        }
        return "Every service, those first that ended with an error or by a signal\n\n"
            + ([row("state", "id", "of", "label")] + rows).joined(separator: "\n")
    }

    /// The service to show in detail: one with a label that is not Apple's where there is one, then the first of the
    /// list, for a run count that says something.
    private func sample(of services: [Service]) -> Service? {
        let printed = services.filter(\.isPrinted)
        let others = printed.filter { !$0.hasLabelOfApples }
        return inOrder(others.isEmpty ? printed : others).first?.service
    }

    /// Those first that ended with an error or by a signal, then those that run, then the idle ones.
    private func inOrder(_ services: [Service]) -> [(state: ListedState, service: Service)] {
        services.map { (ListedState($0), $0) }
            .sorted { ($0.0, $0.1.label) < ($1.0, $1.1.label) }
    }

    private func words(_ detail: ServiceDetail, of service: Service) -> String {
        let runs = detail.runs.map { "\($0)" } ?? "not available"
        let last =
            switch detail.lastExit {
            case .code(let code): ", the last ended with exit code \(code)"
            case .signal(let signal): ", the last was ended by signal \(signal)"
            case .never: ", none has ended"
            case nil: ""
            }
        return "\(service.label.cleanedName), runs: \(runs)\(last)"
    }

    private func more(on detail: ServiceDetail) -> [String] {
        [("state", detail.state), ("program", detail.program), ("defined in", detail.definition)]
            .map { "\($0): \($1 ?? "not available")" }
    }

    private func words(_ disk: Disk) -> String {
        "\(BytesInWords.onDisk(disk.bytes)), \(BytesInWords.onDisk(disk.freeBytes)) free"
    }

    /// The kilobytes are those that `du -sk` prints: it counts one that is begun as a whole one.
    private func words(_ use: FolderUse) -> String {
        "\(BytesInWords.onDisk(use.bytes)), \((use.bytes + 1023) / 1024) KB as du -sk counts"
    }

    private func more(on use: FolderUse) -> [String] {
        use.refused == 0 ? [] : ["refused, and not in the size: \(use.refused)"]
    }

    private func words(_ power: Power) -> String {
        switch (power.isOnMains, power.charge) {
        case (true, let charge?): "on mains, the battery charged to \(charge)%"
        case (true, nil): "on mains"
        case (false, let charge?): "on battery, charged to \(charge)%"
        case (false, nil): "on battery"
        }
    }

    private func words(_ battery: Battery) -> String {
        "\(battery.cycles) cycles, holds \(battery.capacityPercent)% of its design capacity, "
            + "condition: \(battery.condition)"
    }

    private func words(_ drive: Drive) -> String {
        let wear = drive.log.map {
            "\($0.percentageUsed)%, \(BytesInWords.onDisk($0.bytesWritten)) written"
        }
        return "self-test: \(drive.selfTest ?? "not available"), wear: \(wear ?? "not available")"
    }

    private func more(on drive: Drive) -> [String] {
        guard let warning = drive.log?.criticalWarning, warning != 0 else { return [] }
        return ["the drive warns, by the bits \(String(warning, radix: 2))"]
    }

    private func words(_ temperatures: Temperatures) -> String {
        if let core = temperatures.hottestCore {
            return "hottest of the cores \(celsius(core.degrees))"
        }
        let hottest = temperatures.sensors.map(\.degrees).max() ?? 0
        return "hottest \(celsius(hottest)), no core among them"
    }

    private func words(_ family: Temperatures.Family) -> String {
        "\(family.name): \(family.count) \(family.count == 1 ? "key" : "keys"), "
            + "hottest \(celsius(family.hottest))"
    }

    private func celsius(_ degrees: Double) -> String {
        String(format: "%.1f °C", degrees)
    }

    private func words(_ memory: Memory) -> String {
        "\(BytesInWords.inMemory(memory.bytes)), \(BytesInWords.inMemory(memory.swapUsedBytes)) of "
            + "\(BytesInWords.inMemory(memory.swapBytes)) swap in use"
    }

    private func words(_ crashes: Crashes) -> String {
        let system = crashes.reports.count { $0.origin == .system }
        let newest = crashes.reports.first.map {
            "; the newest: \($0.process), \($0.date.formatted(.iso8601))"
        }
        return "\(crashes.reports.count) in \(Crashes.days) days, \(system) of them the system's"
            + (newest ?? "")
    }
}

/// What a service does now, in the order of the list. It names the error, where `ServiceState` says *failing*.
private enum ListedState: Comparable {
    case exitCode(Int32)
    case signal(Int32)
    case running
    case idle

    init(_ service: Service) {
        self =
            switch (service.processID, service.lastExit) {
            case (.some, _): .running
            // macOS ends an idle service with signal 9.
            case (nil, .never), (nil, .code(0)), (nil, .signal(9)): .idle
            case (nil, .code(let code)): .exitCode(code)
            case (nil, .signal(let signal)): .signal(signal)
            }
    }

    var words: String {
        switch self {
        case .exitCode(let code): "exit code \(code)"
        case .signal(let signal): "signal \(signal)"
        case .running: "running"
        case .idle: "idle"
        }
    }
}
