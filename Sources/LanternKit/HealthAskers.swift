/// What came of asking for one value of the health. Nothing means not available.
enum HealthAnswer: Sendable {
    case battery(Battery?)
    case drive(Drive?)
    case heat(HeatState?, degrees: Double?)
    case memory(MemoryUse?)
    case crashes(Crashes?)
    case disk(Disk?)
}

/// Asks for the health, each reader on a queue of its own.
struct HealthAskers: Sendable {
    private let battery: Asker<Battery>
    private let drive: Asker<Drive>
    private let heat: Asker<HeatState>
    private let temperatures: Asker<Temperatures>
    private let memory: Asker<Memory>
    private let pressure: Asker<MemoryPressure>
    private let crashes: Asker<Crashes>
    private let disk: Asker<Disk>

    init(_ mac: Mac) {
        battery = Asker(mac.battery)
        drive = Asker(mac.drive)
        heat = Asker(mac.heat)
        temperatures = Asker(mac.temperatures)
        memory = Asker(mac.memory)
        pressure = Asker(mac.pressure)
        crashes = Asker(mac.crashes)
        disk = Asker(mac.disk)
    }

    /// Asks for these at the same time, and gives each answer as it comes: one that hangs holds up no other. It ends
    /// with the last of them.
    func ask(
        for values: some Sequence<HealthValue>, patience: Duration,
        answer: @escaping @Sendable (HealthAnswer) async -> Void
    ) async {
        await withDiscardingTaskGroup { group in
            for value in values {
                group.addTask { await answer(ask(for: value, patience: patience)) }
            }
        }
    }

    private func ask(for value: HealthValue, patience: Duration) async -> HealthAnswer {
        switch value {
        case .battery: return .battery(await battery.ask(patience: patience))
        case .drive: return .drive(await drive.ask(patience: patience))
        case .heat:
            async let temperatures = temperatures.ask(patience: patience)
            let state = await heat.ask(patience: patience)
            return .heat(state, degrees: await temperatures?.hottestCore?.degrees)
        case .memory:
            async let memory = memory.ask(patience: patience)
            let use = MemoryUse(
                pressure: await pressure.ask(patience: patience), memory: await memory)
            return .memory(use.pressure == nil && use.memory == nil ? nil : use)
        case .crashes: return .crashes(await crashes.ask(patience: patience))
        case .disk: return .disk(await disk.ask(patience: patience))
        }
    }
}
