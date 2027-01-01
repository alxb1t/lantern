import Foundation

/// Keeps the place of the window in a small file in the data folder.
@MainActor
public final class WindowMemory {
    private static let name = "window.json"

    public private(set) var place: WindowPlace
    /// What the file has.
    private var kept: WindowPlace
    private let folder: URL?
    private let settle: Duration
    private let outside: Outside?
    /// Waits until nothing changes any more.
    private var waiting: Task<Void, Never>?

    /// A file that is missing or broken gives the place of a first start. Without a folder nothing is kept. A write that
    /// fails is said through the `outside`.
    public init(
        folder: URL?, settle: Duration = .seconds(1), outside: Outside? = nil
    ) {
        self.folder = folder
        self.settle = settle
        self.outside = outside
        let data = folder.flatMap { try? Data(contentsOf: $0.appending(path: Self.name)) }
        place =
            data.flatMap { try? JSONDecoder().decode(WindowPlace.self, from: $0) } ?? WindowPlace()
        kept = place
    }

    /// Takes in a change, and writes it when it has been quiet for a moment: a drag changes the place at each step.
    public func remember(_ change: (inout WindowPlace) -> Void) {
        var new = place
        change(&new)
        guard new != place else { return }
        place = new
        waiting?.cancel()
        waiting = Task { [weak self, settle] in
            try? await Task.sleep(for: settle)
            if !Task.isCancelled { self?.finish() }
        }
    }

    /// Writes what is not written yet, at once.
    public func finish() {
        waiting?.cancel()
        waiting = nil
        guard let folder, place != kept else { return }
        do {
            try DataFolder.makeFile(Self.name, in: folder)
            // Either the old file or the whole new one is there, and it keeps the rights of the old one.
            try JSONEncoder().encode(place).write(
                to: folder.appending(path: Self.name), options: .atomic)
            kept = place
        } catch {
            outside?.say("The place of the window could not be written: \(error)")
        }
    }
}
