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

    init(_ mac: Mac, patience: Duration) {
        battery = Asker(mac.battery, patience: patience)
        drive = Asker(mac.drive, patience: patience)
        heat = Asker(mac.heat, patience: patience)
        temperatures = Asker(mac.temperatures, patience: patience)
        memory = Asker(mac.memory, patience: patience)
        pressure = Asker(mac.pressure, patience: patience)
        crashes = Asker(mac.crashes, patience: patience)
        disk = Asker(mac.disk, patience: patience)
    }

    /// Asks for these at the same time, and gives each answer as it comes: one that hangs holds up no other. It ends
    /// with the last of them.
    func ask(
        for values: some Sequence<HealthValue>,
        answer: @escaping @Sendable (HealthAnswer) async -> Void
    ) async {
        await withDiscardingTaskGroup { group in
            for value in values {
                group.addTask { await answer(ask(for: value)) }
            }
        }
    }

    private func ask(for value: HealthValue) async -> HealthAnswer {
        switch value {
        case .battery: return .battery(await battery.ask())
        case .drive: return .drive(await drive.ask())
        case .heat:
            async let temperatures = temperatures.ask()
            let state = await heat.ask()
            return .heat(state, degrees: await temperatures?.hottestCore?.degrees)
        case .memory:
            async let memory = memory.ask()
            let use = MemoryUse(pressure: await pressure.ask(), memory: await memory)
            return .memory(use.pressure == nil && use.memory == nil ? nil : use)
        case .crashes: return .crashes(await crashes.ask())
        case .disk: return .disk(await disk.ask())
        }
    }
}
