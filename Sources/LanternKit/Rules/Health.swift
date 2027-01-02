import Foundation

/// A value, and when it was read.
public struct Dated<Value: Equatable & Sendable>: Equatable, Sendable {
    public let value: Value
    public let date: Date

    public init(_ value: Value, date: Date) {
        self.value = value
        self.date = date
    }
}

/// The heat of the Mac, at a reading and over its day.
public struct Heat: Codable, Equatable, Sendable {
    package let state: HeatState
    /// Of the hottest core. Nothing when no core has a sensor that answers.
    package let degrees: Double?
    /// How long the state was above nominal that day until then: a reading that is stands for the time since the one
    /// before.
    package let secondsAboveNominal: Double

    public init(state: HeatState, degrees: Double?, secondsAboveNominal: Double) {
        self.state = state
        self.degrees = degrees
        self.secondsAboveNominal = secondsAboveNominal
    }
}

/// The memory with its pressure. Each comes from a place of its own, and may be missing alone.
public struct MemoryUse: Codable, Equatable, Sendable {
    package let pressure: MemoryPressure?
    /// With the swap.
    public let memory: Memory?
    /// How long the pressure was above normal that day until then, counted as for the heat. Nothing for a day on which
    /// nobody counted.
    public let secondsAboveNormal: Double?

    public init(pressure: MemoryPressure?, memory: Memory?, secondsAboveNormal: Double? = nil) {
        self.pressure = pressure
        self.memory = memory
        self.secondsAboveNormal = secondsAboveNormal
    }
}

/// The crashes of the last 30 days.
public struct CrashCount: Codable, Equatable, Sendable {
    package let count: Int
    public let newest: CrashReport?

    public init(count: Int, newest: CrashReport?) {
        self.count = count
        self.newest = newest
    }

    init(_ crashes: Crashes) {
        self.init(count: crashes.reports.count, newest: crashes.reports.first)
    }
}

/// The values that are read with the health, in the order of the view. The disk has a view of its own. The names stand
/// in the record: they never change.
public enum HealthValue: String, CaseIterable, Sendable {
    case battery, drive, heat, memory, crashes, disk

    /// Those of the Health view, from the top to the bottom: the disk has a view of its own.
    static let inView = allCases.filter { $0 != .disk }
}

extension HealthValue {
    /// The battery and the SSD are asked through a slow tool: until it answers, once a day (plan 00, D3; plan 12, D3).
    var isAskedOnceADay: Bool {
        switch self {
        case .battery, .drive: true
        case .heat, .memory, .crashes, .disk: false
        }
    }
}

/// The health of the Mac. What is not available is nothing.
public struct Health: Equatable, Sendable {
    public internal(set) var battery: Dated<Battery>?
    package internal(set) var drive: Dated<Drive>?
    package internal(set) var heat: Dated<Heat>?
    public internal(set) var memory: Dated<MemoryUse>?
    package internal(set) var crashes: Dated<CrashCount>?
    package internal(set) var disk: Dated<Disk>?

    public init(
        battery: Dated<Battery>? = nil, drive: Dated<Drive>? = nil, heat: Dated<Heat>? = nil,
        memory: Dated<MemoryUse>? = nil, crashes: Dated<CrashCount>? = nil,
        disk: Dated<Disk>? = nil
    ) {
        self.battery = battery
        self.drive = drive
        self.heat = heat
        self.memory = memory
        self.crashes = crashes
        self.disk = disk
    }

    /// Nothing for what is not available, and for the crashes.
    package func status(of value: HealthValue) -> Status? {
        switch value {
        case .battery: battery?.value.status
        case .drive: drive?.value.status
        case .heat: heat?.value.state.status
        case .memory: memory?.value.pressure?.status
        case .crashes: crashes?.value.status
        case .disk: disk?.value.status
        }
    }

    /// The value of the Health view with the worst state, and the first of them on a tie. Nothing when none has one.
    public var worst: HealthValue? {
        var worst: (value: HealthValue, status: Status)?
        for value in HealthValue.inView {
            guard let status = status(of: value) else { continue }
            if worst.map({ status > $0.status }) ?? true { worst = (value, status) }
        }
        return worst?.value
    }

    /// The state of that value.
    var worstStatus: Status? { worst.flatMap(status) }
}

/// What the record has of one day: each value as it was read last on it.
public struct HealthDay: Equatable, Sendable {
    public let day: Day
    public let health: Health
    /// The crash reports of that day alone. The reports go back 30 days, so days before the first reading have them
    /// too.
    public let crashReports: Int?

    public init(day: Day, health: Health, crashReports: Int?) {
        self.day = day
        self.health = health
        self.crashReports = crashReports
    }
}
