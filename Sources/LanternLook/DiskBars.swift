import LanternKit
import SwiftUI

/// The panel with the key and the two bars. The pointer over a part lights it and its row.
struct DiskPanel: View {
    let panel: DiskContent.Panel
    let pointed: KnownPlace?
    let point: (KnownPlace, Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // In a narrow window, with the state of a low disk in it, the gaps are smaller, between the keys and then
            // in each of them too, so that no size is cut.
            ViewThatFits(in: .horizontal) {
                keys(spacing: Space.eight.points, inside: Space.three.points)
                keys(spacing: Space.six.points, inside: Space.three.points)
                keys(spacing: Space.four.points, inside: Space.two.points)
            }
            .font(.token(.row))
            .lineLimit(1)
            .frame(height: TypeToken.row.line)
            .padding(.bottom, Space.four.points)
            bars
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(panel.spoken)
                .accessibilityAddTraits(.isImage)
        }
        // The edge of the panel is its first point.
        .padding(EdgeInsets(top: 12, leading: 13, bottom: 13, trailing: 13))
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(.inWindow, status: panel.status)
    }

    private func keys(spacing: Double, inside: Double) -> some View {
        HStack(spacing: spacing) {
            ForEach(panel.key.indices, id: \.self) { key(panel.key[$0], spacing: inside) }
        }
    }

    private func key(_ key: DiskContent.Key, spacing: Double) -> some View {
        HStack(spacing: spacing) {
            swatch(key.kind)
                .frame(width: 10, height: 10)
            Text(key.title).foregroundStyle(Color(ColourToken.textSecondary))
            Text(key.size)
            if let status = key.status, let word = key.word {
                StateMark(status: status)
                Text(word)
                    .fontWeight(.semibold)
                    .foregroundStyle(Color(status.colour))
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func swatch(_ kind: DiskContent.Key.Kind) -> some View {
        let shape = RoundedRectangle(cornerRadius: 2.5, style: .circular)
        switch kind {
        case .known: shape.fill(Color(ColourToken.chartInk))
        case .other, .used: shape.fill(Color(ColourToken.chartSoft))
        case .free: shape.strokeBorder(Color(ColourToken.lineScale), lineWidth: 1)
        }
    }

    private var bars: some View {
        VStack(alignment: .leading, spacing: 0) {
            GeometryReader { room in
                upper(width: room.size.width)
            }
            .frame(height: DiskBarDrawing.upperHeight)
            if !panel.parts.isEmpty {
                GeometryReader { room in
                    let known = panel.knownShare * room.size.width
                    PartShape(
                        part: DiskBarDrawing.connector(knownWidth: known, width: room.size.width)
                    )
                    .fill(Color(ColourToken.lineScale))
                }
                .frame(height: DiskBarDrawing.connectorHeight)
                GeometryReader { room in
                    lower(width: room.size.width)
                }
                .frame(height: DiskBarDrawing.lowerHeight)
            }
        }
    }

    private func upper(width: Double) -> some View {
        let widths = DiskBarDrawing.upper(
            knownShare: panel.knownShare, otherShare: panel.otherShare, width: width)
        let shape = RoundedRectangle(cornerRadius: DiskBarDrawing.upperRadius, style: .circular)
        return HStack(spacing: 0) {
            Color(ColourToken.chartInk).frame(width: widths.known)
            Color(ColourToken.chartSoft)
                .frame(width: widths.other)
                // A line of the panel between the two.
                .overlay(alignment: .leading) {
                    if widths.known > 0 { Color(ColourToken.panel).frame(width: 1) }
                }
            Spacer(minLength: 0)
        }
        // Inside the outline.
        .padding(1)
        .frame(width: width, height: DiskBarDrawing.upperHeight, alignment: .leading)
        .clipShape(shape)
        .overlay { shape.strokeBorder(Color(ColourToken.lineScale), lineWidth: 1) }
    }

    private func lower(width: Double) -> some View {
        let widths = DiskBarDrawing.parts(panel.parts.map(\.bytes), width: width)
        return HStack(spacing: DiskBarDrawing.gap) {
            ForEach(Array(zip(panel.parts, widths)), id: \.0.place) { part, width in
                view(of: part, width: width)
            }
        }
    }

    private func view(of part: DiskContent.Part, width: Double) -> some View {
        let isPointed = pointed == part.place
        let text: ColourToken =
            isPointed ? .accent : part.isSoft ? .textSecondary : .textPrimary
        // A part that is too narrow for its name has it in the tooltip.
        return ViewThatFits(in: .horizontal) {
            Text(part.name)
                .font(.token(.caption))
                .foregroundStyle(Color(text))
                .fixedSize()
                .padding(.leading, DiskBarDrawing.nameInset)
            Color.clear.frame(width: 0)
        }
        .frame(width: width, height: DiskBarDrawing.lowerHeight, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: DiskBarDrawing.radius, style: .circular)
                .fill(Color(isPointed ? ColourToken.fillSelected : .surfaceTrack))
        }
        .clipped()
        .contentShape(Rectangle())
        .help(part.tooltip)
        .onHover { point(part.place, $0) }
    }
}
