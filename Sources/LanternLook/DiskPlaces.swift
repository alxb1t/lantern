import LanternKit
import SwiftUI

/// The column headers and the rows of the known places.
struct DiskPlaces: View {
    let content: DiskContent
    let pointed: KnownPlace?
    let point: (KnownPlace, Bool) -> Void
    /// The row that shows the ring of the keyboard, and the symbol that the keyboard is at.
    let ringed: DiskStop?
    let symbol: DiskSymbol
    let heard: AccessibilityFocusState<DiskStop?>.Binding
    let take: (DiskStep) -> Void

    private var shares: [Double] {
        DiskColumns.places(
            hasNotAllowed: content.hasNotAllowed, isScanning: content.isScanning)
    }

    private var narrowShares: [Double] {
        DiskColumns.narrowPlaces(
            hasNotAllowed: content.hasNotAllowed, isScanning: content.isScanning)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ShareHeader(shares: shares, narrow: narrowShares, titles: content.columnTitles)
            ForEach(content.places, id: \.place) { row in
                view(of: row)
                    .id(DiskStop.place(row.place))
                if let note = row.note {
                    // Under the name, past a sign where the row has one.
                    DiskNote(words: note, isPastASign: row.sign != .none)
                        .padding(.bottom, Space.three.points)
                }
            }
            if let line = content.notAllowedLine {
                // Under the name, past the lock.
                DiskNote(words: line, isPastASign: true)
            }
        }
    }

    private func view(of row: DiskContent.Place) -> some View {
        let stop = DiskStop.place(row.place)
        let isRinged = ringed == stop
        let isLit = pointed == row.place || isRinged
        // A row with `Open System Settings` is higher, as one with a chart is.
        return ListRow(
            isHovered: pointed == row.place, isFocused: isRinged, hasChart: row.offersSettings,
            isFlush: true
        ) {
            ShareColumns(shares: shares, narrow: narrowShares) {
                name(row).cell(.leading)
                Text(row.size)
                    .fontWeight(row.isOld ? .semibold : nil)
                    .foregroundStyle(colour(isSoft: row.isSoft))
                    .wholeCell()
                Text(row.used)
                    .fontWeight(row.isOld ? .semibold : nil)
                    .foregroundStyle(colour(isSoft: row.isSoft || !row.isOld))
                    .wholeCell()
                // With a least width of its own: `Open System Settings` is wider than its column, and reaches into the
                // empty one before it, not over the edge of the list.
                last(row, isLit: isLit, isRinged: isRinged)
                    .frame(minWidth: 0, maxWidth: .infinity, alignment: .trailing)
            }
        }
        .onHover { point(row.place, $0) }
        // One sentence for VoiceOver. What can be pressed is there only while shown, so the row has it as actions.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.spoken)
        .accessibilityActions {
            if row.hasButtons {
                Button(DiskContent.showInFinderTitle) { take(.showInFinder(row.fullPath)) }
                Button(row.isCopied ? DiskContent.copiedTitle : DiskContent.copyPathTitle) {
                    take(.copyPath(row.fullPath))
                }
            }
            if row.offersSettings {
                Button(DiskContent.openSettingsTitle) { take(.openSystemSettings) }
            }
        }
        .accessibilityFocused(heard, equals: stop)
    }

    private func colour(isSoft: Bool) -> Color {
        Color(isSoft ? ColourToken.textSecondary : .textPrimary)
    }

    private func name(_ row: DiskContent.Place) -> some View {
        HStack(spacing: Space.three.points) {
            sign(row.sign)
            HStack(alignment: .firstTextBaseline, spacing: Space.four.points) {
                Text(row.name)
                    .fontWeight(row.isOld ? .semibold : .medium)
                    .foregroundStyle(colour(isSoft: row.isNameSoft))
                    .layoutPriority(1)
                Text(row.path)
                    .font(.token(.path))
                    .foregroundStyle(colour(isSoft: true))
                    .truncationMode(.middle)
            }
        }
        // A long path ends before the size, as in the smallest window.
        .padding(
            .trailing,
            Space.three.points + (row.isElsewhere ? DiskColumns.elsewhereRoom : 0))
    }

    @ViewBuilder private func sign(_ sign: DiskContent.Place.Sign) -> some View {
        Group {
            switch sign {
            case .none: EmptyView()
            case .read:
                Image(systemName: "checkmark").font(.system(size: 9.5, weight: .semibold))
            case .reading: TurningSign()
            case .waiting:
                Image(systemName: "circlebadge.fill").resizable().frame(width: 3, height: 3)
            case .locked: Image(systemName: "lock").font(.system(size: 10.5, weight: .medium))
            }
        }
        .foregroundStyle(Color(ColourToken.textSecondary))
        .frame(width: sign == .none ? nil : 12, height: sign == .none ? nil : 12)
    }

    /// The column at the right: `Read` while it scans, and else what can be pressed.
    @ViewBuilder private func last(_ row: DiskContent.Place, isLit: Bool, isRinged: Bool)
        -> some View
    {
        if row.offersSettings {
            PushButton(DiskContent.openSettingsTitle) { take(.openSystemSettings) }
                .focusable(false)
                .focusRingAtEdge(isRinged, radius: .radiusControl)
                .fixedSize()
                .frame(height: 22)
        } else if isLit, row.hasButtons {
            HStack(spacing: 3) {
                SymbolButton(.showInFinder) { take(.showInFinder(row.fullPath)) }
                    .focusable(false)
                    .focusRing(isRinged && symbol == .finder, radius: .radiusControl)
                copyButton(row)
                    .focusable(false)
                    .focusRing(isRinged && symbol == .copy, radius: .radiusControl)
            }
            .environment(\.isInPointedRow, true)
            .padding(.trailing, Space.one.points)
        } else {
            Text(row.read).foregroundStyle(Color(ColourToken.textSecondary))
        }
    }

    /// For a moment after the copy it is a checkmark.
    @ViewBuilder private func copyButton(_ row: DiskContent.Place) -> some View {
        let press = { take(.copyPath(row.fullPath)) }
        if row.isCopied {
            Button(action: press) {
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .medium))
                    .frame(width: ControlLook.symbolSide, height: ControlLook.symbolSide)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(DiskContent.copiedTitle)
        } else {
            SymbolButton(.copyPath, press: press)
        }
    }
}

/// A sentence below a row that says why it has no size.
struct DiskNote: View {
    let words: String
    let isPastASign: Bool

    var body: some View {
        Text(words)
            .font(.token(.row))
            .foregroundStyle(Color(ColourToken.textSecondary))
            .fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: TypeToken.row.line)
            .padding(.top, Space.three.points)
            .padding(.leading, isPastASign ? 18 : 0)
    }
}
