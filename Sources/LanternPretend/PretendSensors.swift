import LanternKit

/// Sensors with the degrees that a test gives them.
public struct PretendSensors: SensorSource {
    private let degrees: KeyValuePairs<String, Double>

    public init(_ degrees: KeyValuePairs<String, Double> = [:]) {
        self.degrees = degrees
    }

    public func sensors() -> [Sensor] {
        degrees.map { Sensor(key: $0.key, degrees: $0.value) }
    }
}
