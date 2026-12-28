import SwiftUI

/// Columns that each have their share of the width, side by side. Each cell says with a frame where it stands in its
/// column; one that is wider reaches out as that frame says.
struct ShareColumns: Layout {
    let shares: [Double]

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        let heights = zip(subviews, shares).map { cell, share in
            cell.sizeThatFits(ProposedViewSize(width: width * share, height: proposal.height))
                .height
        }
        return CGSize(width: width, height: heights.max() ?? 0)
    }

    func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) {
        var left = bounds.minX
        for (cell, share) in zip(subviews, shares) {
            let width = bounds.width * share
            cell.place(
                at: CGPoint(x: left, y: bounds.midY), anchor: .leading,
                proposal: ProposedViewSize(width: width, height: bounds.height))
            left += width
        }
    }
}

extension View {
    /// Where this stands in its column.
    func cell(_ alignment: Alignment = .trailing) -> some View {
        frame(maxWidth: .infinity, alignment: alignment)
    }
}
