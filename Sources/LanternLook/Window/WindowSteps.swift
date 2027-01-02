import LanternKit

/// What is done with what the user does in the window. Each one does nothing where nobody has said what it does: the
/// pictures and the tests give the ones that they need.
@MainActor
struct WindowSteps {
    /// The sidebar, or the keyboard there, chooses a view.
    var viewChanged: (Topic) -> Void = { _ in }
    var openSettings: () -> Void = {}
    /// What the user does about the choice on the chart of the Load view.
    var takeStep: (LoadStep) -> Void = { _ in }
    /// What the user chooses on the two switches of the Hogs view.
    var takeList: (HogsList) -> Void = { _ in }
    var takePeriod: (HogsPeriod) -> Void = { _ in }
    /// What the user does in the list of services.
    var takeService: (HogsStep) -> Void = { _ in }
    /// What the user does in the Disk view.
    var takeDisk: (DiskStep) -> Void = { _ in }
}
