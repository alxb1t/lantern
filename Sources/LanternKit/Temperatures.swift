/// One sensor inside the Mac, and what it measures now.
public struct Sensor: Equatable, Sendable {
    /// Its name, as the hardware gives it. Apple does not say where each one sits.
    public let key: String
    /// In degrees Celsius.
    package let degrees: Double

    public init(key: String, degrees: Double) {
        self.key = key
        self.degrees = degrees
    }
}

/// The temperatures inside the Mac, as the System Management Controller gives them: sensors all over the Mac, and
/// among them those of the cores.
public struct Temperatures: Equatable, Sendable {
    /// The sensors whose names begin alike.
    package struct Family: Equatable, Sendable {
        package let name: String
        package let count: Int
        package let hottest: Double

        public init(name: String, count: Int, hottest: Double) {
            self.name = name
            self.count = count
            self.hottest = hottest
        }
    }

    /// The families that sit on the cores: the fast ones and the thrifty ones.
    public static let coreFamilies: Set = ["Tp", "Te"]

    package let sensors: [Sensor]

    public init(sensors: [Sensor]) {
        self.sensors = sensors
    }

    /// Nothing when no core has a sensor that answers.
    package var hottestCore: Sensor? {
        sensors.filter { Self.coreFamilies.contains(family(of: $0)) }
            .max { $0.degrees < $1.degrees }
    }

    /// By name.
    package var families: [Family] {
        Dictionary(grouping: sensors, by: family).map { name, sensors in
            Family(name: name, count: sensors.count, hottest: sensors.map(\.degrees).max() ?? 0)
        }.sorted { $0.name < $1.name }
    }

    /// A key of the controller is a family of two letters and a place: `Tp0D`.
    private func family(of sensor: Sensor) -> String {
        String(sensor.key.prefix(2))
    }
}

/// Gives every sensor that answers, with the figure it gives, whether that can be or not.
public protocol SensorSource: Sendable {
    func sensors() -> [Sensor]
}

/// The degrees, through an interface that Apple does not document: a macOS may come without it.
public struct TemperatureReader: Reader {
    private let controller: any SensorSource

    public init(controller: any SensorSource) {
        self.controller = controller
    }

    public func read() -> Reading<Temperatures> {
        let sensors = controller.sensors().filter(\.isPlausible)
        return Reading(sensors.isEmpty ? nil : Temperatures(sensors: sensors), how: "AppleSMC")
    }
}

extension Sensor {
    /// A sensor whose part sleeps gives 0, and some keys hold a figure that no Mac survives.
    fileprivate var isPlausible: Bool { degrees > 0 && degrees < 150 }
}
