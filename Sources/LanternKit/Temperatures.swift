/// One sensor inside the Mac, and what it measures now.
public struct Sensor: Equatable, Sendable {
    /// Its name, as the hardware gives it. Apple does not say where each one sits.
    public let key: String
    /// In degrees Celsius.
    public let degrees: Double

    public init(key: String, degrees: Double) {
        self.key = key
        self.degrees = degrees
    }
}

/// The temperatures inside the Mac, all from one source.
public struct Temperatures: Equatable, Sendable {
    public enum Source: Sendable {
        /// The System Management Controller: sensors all over the Mac, and among them those of the cores.
        case controller
        /// The sensors of the power unit. None of them sits on a core.
        case powerUnit
    }

    /// The sensors whose names begin alike.
    public struct Family: Equatable, Sendable {
        public let name: String
        public let count: Int
        public let hottest: Double

        public init(name: String, count: Int, hottest: Double) {
            self.name = name
            self.count = count
            self.hottest = hottest
        }
    }

    /// The families of the controller that sit on the cores: the fast ones and the thrifty ones.
    public static let coreFamilies: Set = ["Tp", "Te"]

    public let source: Source
    public let sensors: [Sensor]

    public init(source: Source, sensors: [Sensor]) {
        self.source = source
        self.sensors = sensors
    }

    /// Nothing when no core has a sensor that answers.
    public var hottestCore: Sensor? {
        guard source == .controller else { return nil }
        return sensors.filter { Self.coreFamilies.contains(family(of: $0)) }
            .max { $0.degrees < $1.degrees }
    }

    /// By name.
    public var families: [Family] {
        Dictionary(grouping: sensors, by: family).map { name, sensors in
            Family(name: name, count: sensors.count, hottest: sensors.map(\.degrees).max() ?? 0)
        }.sorted { $0.name < $1.name }
    }

    /// A key of the controller is a family of two letters and a place: `Tp0D`. The sensors of the power unit
    /// have a number at the end: `PMU tdie4`.
    private func family(of sensor: Sensor) -> String {
        switch source {
        case .controller: String(sensor.key.prefix(2))
        case .powerUnit:
            String(sensor.key.reversed().drop { $0.isNumber }.reversed())
        }
    }
}

/// Gives every sensor of one kind that answers, with the figure it gives, whether that can be or not.
public protocol SensorSource: Sendable {
    func sensors() -> [Sensor]
}

/// The degrees, through interfaces that Apple does not document: a macOS may come without them.
public struct TemperatureReader: Reader {
    private let controller: any SensorSource
    private let powerUnit: any SensorSource

    public init(controller: any SensorSource, powerUnit: any SensorSource) {
        self.controller = controller
        self.powerUnit = powerUnit
    }

    public func read() -> Reading<Temperatures> {
        let onController = controller.sensors().filter(\.isPlausible)
        if !onController.isEmpty {
            return Reading(
                Temperatures(source: .controller, sensors: onController), how: Self.controllerName)
        }
        let onPowerUnit = powerUnit.sensors().filter { $0.isPlausible && !$0.isFixed }
        if !onPowerUnit.isEmpty {
            return Reading(
                Temperatures(source: .powerUnit, sensors: onPowerUnit), how: Self.powerUnitName)
        }
        return Reading(nil, how: "\(Self.controllerName), \(Self.powerUnitName)")
    }

    private static let controllerName = "AppleSMC"
    private static let powerUnitName = "IOHIDEventSystemClient"
}

extension Sensor {
    /// A sensor whose part sleeps gives 0, and some keys hold a figure that no Mac survives.
    fileprivate var isPlausible: Bool { degrees > 0 && degrees < 150 }

    /// `PMU tcal` is the figure that the power unit measures against, and no temperature.
    fileprivate var isFixed: Bool { key.hasSuffix(" tcal") }
}
