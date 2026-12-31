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
    /// How often the window has come up again after it was closed, or was opened on another view. The sidebar takes the
    /// keyboard each time.
    var openingsAgain = 0
    /// The view that is chosen.
    var view: Topic {
        didSet { if view != oldValue { viewChanged(view) } }
    }

    @ObservationIgnored private let viewChanged: (Topic) -> Void
    @ObservationIgnored private let openSettings: () -> Void
    /// What the user does about the choice on the chart of the Load view.
    @ObservationIgnored let takeStep: (LoadStep) -> Void
    /// What the user chooses on the two switches of the Hogs view.
    @ObservationIgnored let takeList: (HogsList) -> Void
    @ObservationIgnored let takePeriod: (HogsPeriod) -> Void
    /// What the user does in the list of services.
    @ObservationIgnored let takeService: (HogsStep) -> Void
    /// What the user does in the Disk view.
    @ObservationIgnored let takeDisk: (DiskStep) -> Void

    init(
        _ content: WindowContent, view: Topic, viewChanged: @escaping (Topic) -> Void = { _ in },
        openSettings: @escaping () -> Void = {}, takeStep: @escaping (LoadStep) -> Void = { _ in },
        takeList: @escaping (HogsList) -> Void = { _ in },
        takePeriod: @escaping (HogsPeriod) -> Void = { _ in },
        takeService: @escaping (HogsStep) -> Void = { _ in },
        takeDisk: @escaping (DiskStep) -> Void = { _ in }
    ) {
        self.content = content
        self.view = view
        self.viewChanged = viewChanged
        self.openSettings = openSettings
        self.takeStep = takeStep
        self.takeList = takeList
        self.takePeriod = takePeriod
        self.takeService = takeService
        self.takeDisk = takeDisk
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

    func pressSettings() { openSettings() }
}
