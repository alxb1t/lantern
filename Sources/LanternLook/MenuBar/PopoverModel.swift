import LanternKit
import Observation

/// What an open popover shows, and what its keys do.
@MainActor
@Observable
final class PopoverModel {
    var content: PopoverContent
    /// The button that the keyboard is at.
    private(set) var stop: PopoverStop?

    @ObservationIgnored private let open: (Destination) -> Void
    @ObservationIgnored private let close: () -> Void
    @ObservationIgnored private let dismiss: () -> Void
    @ObservationIgnored private let quit: () -> Void

    init(
        _ content: PopoverContent, open: @escaping (Destination) -> Void,
        close: @escaping () -> Void, dismiss: @escaping () -> Void, quit: @escaping () -> Void
    ) {
        self.content = content
        self.open = open
        self.close = close
        self.dismiss = dismiss
        self.quit = quit
    }

    /// Opens what the button names. The popover closes for it: that is `close`. With Escape it is put away: `dismiss`.
    func press(_ stop: PopoverStop) {
        close()
        open(stop.destination)
    }

    func take(_ key: PopoverKey) {
        switch key {
        case .up, .down, .next, .back: stop = key.moves(from: stop)
        case .press: if let stop { press(stop) }
        case .close: dismiss()
        case .quit: quit()
        }
    }
}
