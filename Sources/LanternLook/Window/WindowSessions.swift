import Foundation
import LanternKit

/// The sessions of the views of the window, the same ones for the life of the app (plan 12, D16). Each is made when it
/// is first asked for. What was chosen in a view is dropped when it is left, but for the list and the period of Hogs and
/// the order of Disk.
///
/// What a session says goes into the model that is there at that moment. While the window is closed there is none, and
/// nothing is kept.
@MainActor
final class WindowSessions {
    private let engine: AppEngine
    private let outside: Outside
    private let announce: @MainActor (String) -> Void
    private let model: @MainActor () -> WindowModel?

    init(
        _ engine: AppEngine, outside: Outside, announce: @escaping @MainActor (String) -> Void,
        model: @escaping @MainActor () -> WindowModel?
    ) {
        self.engine = engine
        self.outside = outside
        self.announce = announce
        self.model = model
    }

    /// What is chosen on the chart stays while the window is open and not seen.
    private(set) lazy var load = LoadSession(
        self.engine, show: { [model] in model()?.load = $0 })
    /// Which list and which period are chosen stays until the app ends.
    private(set) lazy var hogs = HogsSession(
        self.engine, actions: self.outside.actions, announce: self.announce,
        show: { [model] in model()?.hogs = $0 })
    /// The sort of the projects stays until the app ends.
    private(set) lazy var disk = DiskSession(
        self.engine, actions: self.outside.actions, announce: self.announce,
        show: { [model] in model()?.disk = $0 })
    private(set) lazy var health = HealthSession(
        self.engine, show: { [model] in model()?.health = $0 })

    /// The one of this view.
    subscript(_ view: Topic) -> any ViewSession {
        switch view {
        case .load: load
        case .hogs: hogs
        case .disk: disk
        case .health: health
        }
    }

    /// Begins to follow what this view says. A following that is cancelled before it has begun never begins: its view
    /// is left by then, and the session would take for shown what no model took, and say it no more at the next opening.
    func following(_ view: Topic) -> Task<Void, Never> {
        let session = self[view]
        return Task { if !Task.isCancelled { await session.follow() } }
    }

    /// What the window is to do with what the user does in it: its own two, and what is a matter of a session.
    func steps(
        viewChanged: @escaping (Topic) -> Void, openSettings: @escaping () -> Void
    ) -> WindowSteps {
        WindowSteps(
            viewChanged: viewChanged,
            openSettings: openSettings,
            takeStep: { [weak self] in self?.load.take($0) },
            takeList: { [weak self] in self?.hogs.choose($0) },
            takePeriod: { [weak self] in self?.hogs.choose($0) },
            takeService: { [weak self] in self?.hogs.take($0) },
            takeDisk: { [weak self] in self?.disk.take($0) })
    }

    /// What a click on a notification of a peak chooses.
    func open(peak stretch: DateInterval) { load.open(peak: stretch) }

    /// The app is the active one again.
    func appBecameActive() { disk.appBecameActive() }
}
