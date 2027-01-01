/// Where the keyboard is in the lists of the Disk view.
public enum DiskStop: Hashable, Sendable {
    case place(KnownPlace)
    /// By the full path of its folder.
    case project(String)
    case showMore
    case settings
}

/// The parts of the Disk view that the keyboard stops at, from the top.
public enum DiskPart: Hashable, Sendable {
    case places, sortBy, projects
}

/// Which of the two symbols of a place the keyboard is at.
public enum DiskSymbol: Sendable {
    case finder, copy
}

extension DiskContent {
    /// The rows of the known places, from the top.
    public var placeStops: [DiskStop] { places.map { .place($0.place) } }

    /// What stands under `Dependency folders`, from the top.
    public var projectStops: [DiskStop] {
        guard let dependencies else { return [] }
        if dependencies.offersSettings { return [.settings] }
        return dependencies.rows.map { .project($0.path) }
            + (dependencies.more == nil ? [] : [.showMore])
            + dependencies.elsewhere.map { .project($0.path) }
            + dependencies.cutOff.map { .project($0.path) }
    }

    /// Whether this part is there to be a stop: the switch of the sort goes with the count, and the projects where
    /// nothing under their heading can be pressed.
    public func has(_ part: DiskPart) -> Bool {
        switch part {
        case .places: true
        case .sortBy: dependencies?.count != nil
        case .projects: !projectStops.isEmpty
        }
    }

    /// Where the keyboard goes when it is at this part and the part is not there any more (plan 14, R10-9): the known
    /// places. Nothing where it stays, or where it is at none of them.
    public func handover(from held: DiskPart?) -> DiskPart? {
        held.flatMap { has($0) ? nil : .places }
    }

    /// What a press does there. `Settings` is not here: it is that of the window.
    public func step(for stop: DiskStop, on symbol: DiskSymbol) -> DiskStep? {
        switch stop {
        case .place(let place):
            guard let row = places.first(where: { $0.place == place }) else { return nil }
            if row.offersSettings { return .openSystemSettings }
            guard row.hasButtons else { return nil }
            return symbol == .finder ? .showInFinder(row.fullPath) : .copyPath(row.fullPath)
        case .showMore: return .showMore
        case .project, .settings: return nil
        }
    }
}
