import LanternKit
import ServiceManagement

/// Lantern's own entry in the login items of macOS.
@MainActor
public final class MacLoginItems: LoginItems {
    public init() {}

    public var state: LoginState {
        switch SMAppService.mainApp.status {
        case .enabled: .present
        case .requiresApproval: .turnedOff
        default: .absent
        }
    }

    public func register() throws { try SMAppService.mainApp.register() }
    public func unregister() throws { try SMAppService.mainApp.unregister() }
}
