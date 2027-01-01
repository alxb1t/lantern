import LanternKit
import Observation

/// What the window shows, and what its sidebar does.
@MainActor
@Observable
final class WindowModel {
    var content: WindowContent
    /// What the Load view says. Nothing until it has been seen.
    var load: LoadContent?
    /// What the Hogs view says. Nothing until it is seen.
    var hogs: HogsContent?
    /// What the Disk view says. Nothing until it is seen.
    var disk: DiskContent?
    /// What the Health view says. Nothing until it is seen.
    var health: HealthContent?
    /// The known place under the pointer, in the bar or in the list.
    var pointed: KnownPlace?
    /// The room that a scroll bar of this Mac takes when it shows: 0 for one that lies over the content.
    var barRoom = 0.0
    /// How often the window, while it was open, was opened on another view. The sidebar takes the keyboard each time.
    var openingsAgain = 0
    /// The view that is chosen.
    var view: Topic {
        didSet { if view != oldValue { steps.viewChanged(view) } }
    }

    @ObservationIgnored let steps: WindowSteps

    init(_ content: WindowContent, view: Topic, steps: WindowSteps = WindowSteps()) {
        self.content = content
        self.view = view
        self.steps = steps
    }

    /// Goes to the view above or below in the sidebar, and stays at the last one.
    func move(_ step: Step) {
        let views = Topic.allCases
        guard let place = views.firstIndex(of: view) else { return }
        view = views[min(max(place + step.rawValue, 0), views.count - 1)]
    }

    enum Step: Int {
        case up = -1
        case down = 1
    }

    func pressSettings() { steps.openSettings() }

    /// Drops what this view said, and what of it is kept here.
    func forget(_ view: Topic) {
        switch view {
        case .load: load = nil
        case .hogs: hogs = nil
        case .disk:
            disk = nil
            pointed = nil
        case .health: health = nil
        }
    }
}
