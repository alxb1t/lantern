import LanternKit
import SwiftUI

/// The Hogs view, under the header. `docs/design/SPEC.md`, section 5.2.
///
/// Each of its lists is one stop of the keyboard, after the switches. In the processes Up, Down, Page Up and Page Down
/// scroll; in the services Up and Down go from row to row, and Page Up and Page Down scroll.
struct HogsView: View {
    let content: HogsContent
    let take: (HogsStep) -> Void
    /// The room that a scroll bar of this Mac takes when it shows.
    let barRoom: Double

    var body: some View {
        switch content.list {
        case .processes: Processes(list: content.processes, barRoom: barRoom)
        case .services:
            ServicesView(services: content.services, take: take, barRoom: barRoom)
        }
    }
}

/// The processes that used the most CPU time. It scrolls under the header.
private struct Processes: View {
    /// Nothing before the first answer of the record.
    let list: HogsContent.Processes?
    let barRoom: Double

    var body: some View {
        ScrollingStop(barRoom: barRoom) {
            if let list {
                ProcessList(hogs: list)
            } else {
                Color.clear.frame(height: 1)
            }
        }
    }
}
