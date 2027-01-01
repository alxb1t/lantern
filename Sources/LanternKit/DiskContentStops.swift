/// Where the keyboard is in the lists of the Disk view.
public enum DiskStop: Hashable, Sendable {
    case place(KnownPlace)
    /// By the full path of its folder.
    case project(String)
    case showMore
    case settings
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
