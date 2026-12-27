import Foundation

extension Mac {
    /// Every value of this Mac, read now, as text: the long lists first, then one line for each value with
    /// how it was read and how long that took. So a terminal ends on the lines, not in a list.
    ///
    /// Of all the folders it reads the size of one, by its path.
    public func report(
        folder: String, timedBy clock: some Clock<Duration> = ContinuousClock()
    ) -> String {
        let load = Timed(self.load, by: clock)
        let processes = Timed(self.processes, by: clock)
        let userServices = Timed(self.userServices, by: clock)
        let systemServices = Timed(self.systemServices, by: clock)
        let services = (userServices.value ?? []) + (systemServices.value ?? [])
        let sample = sample(of: services)
        let detail = Timed(by: clock) {
            sample.map { serviceDetail.read($0.label, in: $0.domain) }
                ?? Reading(nil, how: "no service to ask for")
        }
        let disk = Timed(self.disk, by: clock)
        let folderSize = Timed(by: clock) { self.folderSize.read(folder) }
        let power = Timed(self.power, by: clock)
        let battery = Timed(self.battery, by: clock)
        let drive = Timed(self.drive, by: clock)
        let heat = Timed(self.heat, by: clock)
        let temperatures = Timed(self.temperatures, by: clock)
        let memory = Timed(self.memory, by: clock)
        let crashes = Timed(self.crashes, by: clock)
        let ranked = processes.value?.sorted { ($1.cpuTime, $0.id) < ($0.cpuTime, $1.id) }

        let lines = [
            Line("load", load, value: load.value.map(words)),
            Line(
                "processes", processes, value: ranked.map(words),
                details: ranked.map(heaviest) ?? []
            ),
            Line("user services", userServices, value: userServices.value.map(words)),
            Line("system services", systemServices, value: systemServices.value.map(words)),
            Line(
                "one service", detail,
                value: sample.flatMap { sample in detail.value.map { words($0, of: sample) } },
                details: detail.value.map(more) ?? []),
            Line("disk", disk, value: disk.value.map(words)),
            Line(
                "one folder", folderSize,
                value: folderSize.value.map { "\(folder): \(words($0))" },
                details: folderSize.value.map(more) ?? [folder]),
            Line("power", power, value: power.value.map(words)),
            Line("battery", battery, value: battery.value.map(words)),
            Line(
                "SSD", drive, value: drive.value.map(words),
                details: drive.value?.log.map(more) ?? []),
            Line("heat", heat, value: heat.value.map { "thermal state \($0)" }),
            Line(
                "degrees", temperatures, value: temperatures.value.map(words),
                details: temperatures.value?.families.map(words) ?? []),
            Line("memory", memory, value: memory.value.map(words)),
            Line(
                "crashes", crashes, value: crashes.value.map(words),
                details: crashes.value?.unreadable.map { "not readable: \($0)" } ?? []),
        ]
        return [
            ranked.map(everyProcess),
            services.isEmpty ? nil : everyService(services),
            "What Lantern reads on this Mac\n\n" + text(of: lines),
        ].compactMap(\.self).joined(separator: "\n\n")
    }

    private func words(_ load: Load) -> String {
        let averages = [load.oneMinute, load.fiveMinutes, load.fifteenMinutes]
            .map { String(format: "%.2f", $0) }
        return "\(averages[0]), \(averages[1]) and \(averages[2]) over 1, 5 and 15 minutes, "
            + "on \(load.cores) cores"
    }

    private func words(_ processes: [RunningProcess]) -> String {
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
        let states = services.map(ServiceState.init)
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
                service.domain == .system ? "system" : "user", service.label)
        }
        return "Every service, those first that ended with an error or by a signal\n\n"
            + ([row("state", "id", "of", "label")] + rows).joined(separator: "\n")
    }

    /// The service to show in detail: one that is not Apple's where there is one, then the first of the
    /// list, for a run count that says something.
    private func sample(of services: [Service]) -> Service? {
        let others = services.filter { !$0.label.hasPrefix("com.apple.") }
        return inOrder(others.isEmpty ? services : others).first?.service
    }

    /// Those first that ended with an error or by a signal, then those that run, then the idle ones.
    private func inOrder(_ services: [Service]) -> [(state: ServiceState, service: Service)] {
        services.map { (ServiceState($0), $0) }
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
        return "\(service.label), runs: \(runs)\(last)"
    }

    private func more(on detail: ServiceDetail) -> [String] {
        [("state", detail.state), ("program", detail.program), ("defined in", detail.definition)]
            .map { "\($0): \($1 ?? "not available")" }
    }

    private func words(_ disk: Disk) -> String {
        "\(BytesInWords.onDisk(disk.bytes)), \(BytesInWords.onDisk(disk.freeBytes)) free"
    }

    /// The kilobytes are those that `du -sk` prints: it counts one that is begun as a whole one.
    private func words(_ size: FolderSize) -> String {
        "\(BytesInWords.onDisk(size.bytes)), \((size.bytes + 1023) / 1024) KB as du -sk counts"
    }

    private func more(on size: FolderSize) -> [String] {
        size.refused == 0 ? [] : ["refused, and not in the size: \(size.refused)"]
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

    private func more(on log: DriveLog) -> [String] {
        log.criticalWarning == 0
            ? [] : ["the drive warns, by the bits \(String(log.criticalWarning, radix: 2))"]
    }

    private func words(_ temperatures: Temperatures) -> String {
        if let core = temperatures.hottestCore {
            return "hottest of the cores \(celsius(core.degrees))"
        }
        let place =
            switch temperatures.source {
            case .controller: ""
            case .powerUnit: " on the power unit"
            }
        let hottest = temperatures.sensors.map(\.degrees).max() ?? 0
        return "hottest\(place) \(celsius(hottest)), no core among them"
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

/// What a service does now, in the order of the list.
private enum ServiceState: Comparable {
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
