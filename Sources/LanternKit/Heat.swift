import Foundation

/// How far macOS slows the Mac down for its heat, from not at all to as far as it can.
public enum HeatState: Int, CaseIterable, Comparable, Sendable {
    case nominal
    case fair
    case serious
    case critical

    public static func < (one: HeatState, other: HeatState) -> Bool {
        one.rawValue < other.rawValue
    }
}

/// The thermal state, as the system tells it to every app.
public struct ThermalStateReader: Reader {
    private let state: @Sendable () -> ProcessInfo.ThermalState

    public init(
        state: @escaping @Sendable () -> ProcessInfo.ThermalState = {
            ProcessInfo.processInfo.thermalState
        }
    ) {
        self.state = state
    }

    public func read() -> Reading<HeatState> {
        usleep(500_000)
        let heat: HeatState? =
            switch state() {
            case .nominal: .nominal
            case .fair: .fair
            case .serious: .serious
            case .critical: .critical
            @unknown default: nil
            }
        return Reading(heat, how: "ProcessInfo")
    }
}
