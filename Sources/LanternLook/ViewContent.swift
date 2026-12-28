import LanternKit
import SwiftUI

// What each of the four views puts into the window. The iteration that builds a view replaces its case here with the
// view: 3 Load, 4 Hogs, 5 Disk, 6 Health. Until then it is empty (plan 02, D12).

/// What stands under the header, from its top left. It has the room between the paddings of the window.
struct ViewContent: View {
    let view: Topic

    var body: some View {
        switch view {
        case .load, .hogs, .disk, .health: Color.clear
        }
    }
}

/// What stands in the header beside the name of the view, such as the list switch of Hogs.
struct ViewHeaderLeft: View {
    let view: Topic

    var body: some View {
        switch view {
        case .load, .hogs, .disk, .health: EmptyView()
        }
    }
}

/// What stands at the right of the header, after the lantern sign: a read time, a switch, a count, a button.
struct ViewHeaderRight: View {
    let view: Topic
    let readTime: String

    var body: some View {
        switch view {
        case .load, .health:
            Text(readTime)
                .font(.token(.caption))
                .foregroundStyle(Color(ColourToken.textSecondary))
                .allowsHitTesting(false)
        case .hogs, .disk: EmptyView()
        }
    }
}
