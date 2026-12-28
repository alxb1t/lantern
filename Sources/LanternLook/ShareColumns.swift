import SwiftUI

/// Columns that each have their share of the width, side by side. Each cell says with a frame where it stands in its
/// column; one that is wider reaches out as that frame says.
struct ShareColumns: Layout {
    let shares: [Double]
    /// Those of a list narrower than `DiskColumns.narrowList`, where they are others.
    var narrow: [Double]? = nil

    private func shares(in width: Double) -> [Double] {
        width < DiskColumns.narrowList ? narrow ?? shares : shares
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        let heights = zip(subviews, shares(in: width)).map { cell, share in
            cell.sizeThatFits(ProposedViewSize(width: width * share, height: proposal.height))
                .height
        }
        return CGSize(width: width, height: heights.max() ?? 0)
    }

    func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) {
        var left = bounds.minX
        for (cell, share) in zip(subviews, shares(in: bounds.width)) {
            let width = bounds.width * share
            cell.place(
                at: CGPoint(x: left, y: bounds.midY), anchor: .leading,
                proposal: ProposedViewSize(width: width, height: bounds.height))
            left += width
        }
    }
}

/// The headers over such columns: the first stands left, as the names under it do, and the others right.
struct ShareHeader: View {
    let shares: [Double]
    var narrow: [Double]? = nil
    let titles: [String]

    var body: some View {
        ShareColumns(shares: shares, narrow: narrow) {
            ForEach(titles.indices, id: \.self) { place in
                Text(titles[place]).cell(place == 0 ? .leading : .trailing)
            }
        }
        .columnHeader()
    }
}

extension View {
    /// Where this stands in its column.
    func cell(_ alignment: Alignment = .trailing) -> some View {
        frame(maxWidth: .infinity, alignment: alignment)
    }

    /// Words that stand at the right of their column and stay whole there: wider than it, as in a narrow window, they
    /// reach out to the left.
    func wholeCell() -> some View {
        // With a least width of its own: the frame is otherwise as wide as the words, and they reach out to the right.
        fixedSize().frame(minWidth: 0, maxWidth: .infinity, alignment: .trailing)
    }
}
